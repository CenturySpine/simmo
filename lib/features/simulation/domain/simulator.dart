import 'dart:math';

import 'guarantee.dart';
import 'income_tax.dart';
import 'insurance.dart';
import 'notary_fees.dart';
import 'ptz.dart';
import 'rules.dart';
import 'simulation_input.dart';
import 'simulation_result.dart';

/// Runs the simulation: computes the two [SimulationInput.computed] main
/// parameters from the three others, then the full financing plan.
SimulationResult simulate(SimulationInput input) {
  final computed = input.computed;
  assert(isSolvable(computed));
  final target = targetMonthly(input);
  final months = input.durationMonths;
  double monthly(double price, double down, int n) =>
      _plan(input, price, down, n).maxMonthly;

  if (computed.contains(MainField.loan)) {
    final price = input.price;
    final down = input.downPayment;
    if (computed.contains(MainField.payment)) {
      return _result(input, _plan(input, price, down, months));
    }
    if (computed.contains(MainField.duration)) {
      return _shortestDuration(input, price, down, target);
    }
    if (computed.contains(MainField.price)) {
      if (target < 0 || monthly(0, down, months) > target) {
        return _result(input, _plan(input, 0, down, months), feasible: false);
      }
      final best = _bisect(0, 20e6, (p) => monthly(p, down, months) <= target);
      return _result(input, _plan(input, best.floorToDouble(), down, months));
    }
    // Down payment: it pays at least the fees not financed.
    final floor = _minDown(input, price);
    if (monthly(price, floor, months) <= target) {
      return _result(input, _plan(input, price, floor, months));
    }
    final all = _fixedCosts(input, price);
    if (target < 0) {
      return _result(input, _plan(input, price, all, months), feasible: false);
    }
    final least = _bisect(
      all,
      floor,
      (d) => monthly(price, d, months) <= target,
    );
    return _result(input, _plan(input, price, least.ceilToDouble(), months));
  }

  // The loan is an input: the financing plan gives the price or the down
  // payment, then the repayment side gives the duration or the payment.
  final loan = max(0.0, input.loanAmount);
  var price = input.price;
  var down = input.downPayment;
  var feasible = true;
  if (computed.contains(MainField.price)) {
    feasible = _borrowed(input, 0, down) <= loan;
    price = feasible
        ? _bisect(0, 20e6, (p) => _borrowed(input, p, down) <= loan)
        : 0;
  } else {
    final ptz = ptzOutcome(input, _operationCost(input, price));
    final guarantee = loan > 0 ? _split(input, ptz, loan).guarantee : 0;
    down = _fixedCosts(input, price) + guarantee - loan;
    feasible =
        down >=
        _unfinancedFixed(input, price) +
            (input.unfinanced.contains(Fee.guarantee) ? guarantee : 0);
    down = max(0, down);
  }
  if (computed.contains(MainField.payment)) {
    return _result(
      input,
      _plan(input, price, down, months),
      feasible: feasible,
    );
  }
  final result = _shortestDuration(input, price, down, target);
  return feasible
      ? result
      : _result(
          input,
          _plan(input, price, down, result.durationMonths),
          feasible: false,
        );
}

/// Value closest to [to] for which [ok] holds, assuming it holds at [from].
double _bisect(double from, double to, bool Function(double) ok) {
  var good = from;
  var bad = to;
  for (var i = 0; i < 60; i++) {
    final mid = (good + bad) / 2;
    ok(mid) ? good = mid : bad = mid;
  }
  return good;
}

SimulationResult _shortestDuration(
  SimulationInput input,
  double price,
  double down,
  double target,
) {
  for (var months = 12; months <= 360; months++) {
    final plan = _plan(input, price, down, months);
    if (plan.maxMonthly <= target) return _result(input, plan);
  }
  return _result(input, _plan(input, price, down, 360), feasible: false);
}

/// Price, notary fees, works, agency, co-ownership calls, bank, broker and
/// added fees: everything to pay except the guarantee.
double _fixedCosts(SimulationInput input, double price) =>
    price +
    _notary(input, price) +
    input.works +
    input.agencyFees +
    input.condoCalls +
    input.bankFees +
    input.brokerFees +
    input.extraFees.fold(0.0, (sum, fee) => sum + fee.amount);

/// The fixed costs besides the price, as [Fee] amounts.
Map<Fee, double> _feeAmounts(SimulationInput input, double price) => {
  Fee.notary: _notary(input, price),
  Fee.agency: input.agencyFees,
  Fee.works: input.works,
  Fee.condoCalls: input.condoCalls,
  Fee.bank: input.bankFees,
  Fee.broker: input.brokerFees,
};

/// Fees left to the down payment, the guarantee aside.
double _unfinancedFixed(SimulationInput input, double price) =>
    _feeAmounts(input, price).entries
        .where((e) => input.unfinanced.contains(e.key))
        .fold(0.0, (sum, e) => sum + e.value) +
    input.extraFees
        .where((fee) => !fee.financed)
        .fold(0.0, (sum, fee) => sum + fee.amount);

/// Least down payment: the fees not financed.
double _minDown(SimulationInput input, double price) {
  final fixed = _unfinancedFixed(input, price);
  if (!input.unfinanced.contains(Fee.guarantee)) return fixed;
  final ptz = ptzOutcome(input, _operationCost(input, price));
  final (_, split) = _financing(input, ptz, _fixedCosts(input, price) - fixed);
  return fixed + split.guarantee;
}

double _notary(SimulationInput input, double price) =>
    input.notaryFees ??
    notaryFees(
      price: price,
      newBuild: input.propertyKind == PropertyKind.newBuild,
      departmentRate: input.firstTimeBuyer || !input.raisedTransferTax
          ? Rules.departmentRateStandard
          : Rules.departmentRateRaised,
      furniture: input.furniture,
      miscFees: input.notaryMiscFees,
    );

/// Price, works and agency fees: the PTZ operation cost (notary excluded).
double _operationCost(SimulationInput input, double price) =>
    price + input.works + input.agencyFees;

/// A total loan split between the PTZ, Action Logement, the added loans and
/// the main loan, with the guarantee it costs.
class _Split {
  _Split(this.ptz, this.actionLogement, this.extras, this.main, this.guarantee);

  final double ptz;
  final double actionLogement;

  /// One amount per [SimulationInput.extraLoans].
  final List<double> extras;
  final double main;
  final double guarantee;
}

_Split _split(SimulationInput input, PtzOutcome ptz, double borrowed) {
  final ratio = ptz.otherLoansRatio;
  final ptzAmount = min(ptz.maxAmount, borrowed * ratio / (1 + ratio));
  var rest = borrowed - ptzAmount;
  // Fixed amounts, within what is left to borrow.
  double take(double amount) {
    final taken = max(0.0, min(amount, rest));
    rest -= taken;
    return taken;
  }

  final al = take(min(input.actionLogement, Rules.actionLogementMax));
  final extras = [for (final loan in input.extraLoans) take(loan.amount)];
  final main = rest;
  double fee(double amount) =>
      creditLogementFee(amount, efficientHome: input.efficientHome);
  // Crédit Logement charges each loan; Action Logement needs no guarantee.
  final guarantee = borrowed <= 0
      ? 0.0
      : input.guaranteeFees ??
            fee(main) + fee(ptzAmount) + extras.fold(0.0, (s, a) => s + fee(a));
  return _Split(ptzAmount, al, extras, main, guarantee);
}

/// Total borrowed and its split. The guarantee is financed too: fixed point
/// of borrowed = need + guarantee(borrowed), the fee growing by less than
/// 1.5% of the loan.
(double, _Split) _financing(
  SimulationInput input,
  PtzOutcome ptz,
  double need,
) {
  if (need <= 0) return (0, _split(input, ptz, 0));
  var borrowed = need;
  var split = _split(input, ptz, borrowed);
  for (var i = 0; i < 100; i++) {
    final next = need + split.guarantee;
    if ((next - borrowed).abs() < 1e-9) break;
    borrowed = next;
    split = _split(input, ptz, borrowed);
  }
  return (borrowed, split);
}

double _borrowed(SimulationInput input, double price, double down) {
  final ptz = ptzOutcome(input, _operationCost(input, price));
  return _financing(input, ptz, _fixedCosts(input, price) - down).$1;
}

double _insuranceRate(SimulationInput input) =>
    input.insuranceRate ??
    usualInsuranceRate(
      age: input.borrowerAge,
      bankContract: input.bankInsurance,
    );

/// Withholding rate: typed from the payslip, or the income tax estimated
/// from the reference tax income over the net income.
double _withholdingRate(SimulationInput input) {
  final typed = input.withholdingRate;
  if (typed != null) return typed;
  if (input.netMonthlyIncome <= 0) return 0;
  final tax = annualIncomeTax(
    taxableIncome: input.referenceTaxIncome,
    couple: input.couple,
    children: input.children,
  );
  return tax / 12 / input.netMonthlyIncome;
}

/// Monthly payment allowed by the effort parameter (all loans, insurance
/// included).
double targetMonthly(SimulationInput input) => switch (input.effortMode) {
  EffortMode.payment => input.monthlyPayment,
  EffortMode.allIn => input.housingBudget - input.runningCosts,
  EffortMode.debtRatio =>
    input.debtRatio * retainedIncome(input) - input.otherLoans,
};

double retainedIncome(SimulationInput input) =>
    input.netMonthlyIncome + input.rentalIncome * Rules.rentalIncomeWeight;

class _Loan {
  _Loan(
    this.kind,
    this.amount,
    this.rate,
    double monthlyRate,
    this.deferral,
    this.payments,
    double insuranceRate,
    double coverage, {
    bool onBalance = false,
    bool usualRate = false,
    this.name = '',
  }) : _monthlyRate = monthlyRate {
    var balance = amount;
    for (final payment in payments) {
      _balances.add(max(0.0, balance));
      balance = balance * (1 + monthlyRate) - payment;
    }
    final remaining = _balances.fold(0.0, (a, b) => a + b);
    // Usual rates apply to the initial capital: on the remaining one, the
    // rate that costs as much over the loan.
    this.insuranceRate = onBalance && usualRate && remaining > 0
        ? insuranceRate * amount * months / remaining
        : insuranceRate;
    for (final b in _balances) {
      insurances.add(
        (onBalance ? b : amount) * this.insuranceRate * coverage / 12,
      );
    }
  }

  final LoanKind kind;
  final String name;
  final double amount;
  final double rate;
  final double _monthlyRate;
  final int deferral;

  /// Credit part of each monthly payment.
  final List<double> payments;

  /// On the initial or the remaining capital, as charged.
  late final double insuranceRate;

  /// Insurance of each month: fixed on the initial capital, or falling with
  /// the remaining one.
  final insurances = <double>[];

  /// Capital remaining at the start of each month.
  final _balances = <double>[];

  int get months => payments.length;
  double get interest => payments.fold(0.0, (a, b) => a + b) - amount;
  double get insuranceTotal => insurances.fold(0.0, (a, b) => a + b);

  /// Credit and insurance of month [t] (0-based), 0 once repaid.
  double total(int t) => t < months ? payments[t] + insurances[t] : 0;

  /// Capital remaining after [month] months.
  double balanceAfter(int month) =>
      month >= months ? 0 : max(0.0, _balances[month]);

  double interestUntil(int month) {
    var sum = 0.0;
    for (var t = 0; t < min(month, months); t++) {
      sum += _balances[t] * _monthlyRate;
    }
    return sum;
  }

  double insuranceUntil(int month) =>
      insurances.take(month).fold(0.0, (a, b) => a + b);

  /// Early repayment penalty after [month] months: six months of interest,
  /// at most 3% of the capital remaining (Code de la consommation L313-47).
  double penaltyAfter(int month) {
    final balance = balanceAfter(month);
    return min(balance * _monthlyRate * 6, balance * 0.03);
  }
}

class _Plan {
  _Plan({
    required this.price,
    required this.downPayment,
    required this.months,
    required this.notary,
    required this.guarantee,
    required this.totalCost,
    required this.ptz,
    required this.loans,
    required this.totals,
  });

  final double price;
  final double downPayment;
  final int months;
  final double notary;
  final double guarantee;
  final double totalCost;
  final PtzOutcome ptz;
  final List<_Loan> loans;

  /// Total monthly payment (insurance included), month by month.
  final List<double> totals;

  double get maxMonthly => totals.fold(0.0, max);
}

/// Monthly rate of a loan: proportional to a nominal rate, equivalent to
/// an actuarial one.
double _monthly(double rate, {bool actuarial = false}) =>
    actuarial ? pow(1 + rate, 1 / 12) - 1 : rate / 12;

_Plan _plan(SimulationInput input, double price, double down, int months) {
  final notary = _notary(input, price);
  final operationCost = _operationCost(input, price);
  final ptz = ptzOutcome(input, operationCost);
  final (_, split) = _financing(input, ptz, _fixedCosts(input, price) - down);
  final guarantee = split.guarantee;
  final ptzAmount = split.ptz;
  final alAmount = split.actionLogement;
  final mainAmount = split.main;
  final insuranceRate = _insuranceRate(input);
  final coverage = input.insuranceCoverage;
  final onBalance = input.insuranceOnBalance;

  final aids = <_Loan>[];
  if (ptzAmount > 0) {
    final deferral = min(ptz.deferralMonths, months);
    final repayment = ptzAmount / ptz.repaymentMonths;
    aids.add(
      _Loan(
        LoanKind.ptz,
        ptzAmount,
        0,
        0,
        deferral,
        [
          for (var t = 0; t < deferral; t++) 0,
          for (var t = 0; t < ptz.repaymentMonths; t++) repayment,
        ],
        insuranceRate,
        coverage,
        onBalance: onBalance,
        usualRate: input.insuranceRate == null,
      ),
    );
  }
  if (alAmount > 0) {
    final alMonths = min(months, Rules.actionLogementMaxMonths);
    final alRate = _monthly(Rules.actionLogementRate);
    aids.add(
      _Loan(
        LoanKind.actionLogement,
        alAmount,
        Rules.actionLogementRate,
        alRate,
        0,
        List.filled(alMonths, _annuity(alAmount, alRate, alMonths)),
        insuranceRate,
        coverage,
        onBalance: onBalance,
        usualRate: input.insuranceRate == null,
      ),
    );
  }
  for (final (k, line) in input.extraLoans.indexed) {
    final amount = split.extras[k];
    if (amount <= 0 || line.months <= 0) continue;
    final rate = _monthly(line.rate, actuarial: line.actuarial);
    aids.add(
      _Loan(
        LoanKind.other,
        amount,
        line.rate,
        rate,
        0,
        List.filled(line.months, _annuity(amount, rate, line.months)),
        line.insuranceRate ?? insuranceRate,
        coverage,
        onBalance: line.insuranceOnBalance,
        usualRate: line.insuranceRate == null && input.insuranceRate == null,
        name: line.name,
      ),
    );
  }

  final monthlyRate = _monthly(input.rate);
  final firstTier = input.firstTierPayment;
  List<double> mainPayments;
  if (input.smoothing && aids.isNotEmpty && firstTier != null) {
    // The bank's first tier while the other loans run, then the annuity of
    // what remains.
    final n = min(months - 1, aids.fold(0, (m, loan) => max(m, loan.months)));
    var balance = mainAmount;
    for (var t = 0; t < n; t++) {
      balance = balance * (1 + monthlyRate) - firstTier;
    }
    mainPayments = [
      for (var t = 0; t < n; t++) firstTier,
      ...List.filled(months - n, _annuity(balance, monthlyRate, months - n)),
    ];
  } else if (input.smoothing && aids.isNotEmpty) {
    // Insurance included, so the total (not just the credit part) is flat.
    final others = List.generate(
      months,
      (t) => aids.fold(0.0, (sum, loan) => sum + loan.total(t)),
    );
    mainPayments = _smoothed(mainAmount, monthlyRate, others);
  } else {
    mainPayments = List.filled(
      months,
      _annuity(mainAmount, monthlyRate, months),
    );
  }
  final loans = [
    if (mainAmount > 0)
      _Loan(
        LoanKind.main,
        mainAmount,
        input.rate,
        monthlyRate,
        0,
        mainPayments,
        insuranceRate,
        coverage,
        onBalance: onBalance,
        usualRate: input.insuranceRate == null,
      ),
    ...aids,
  ];

  final horizon = loans.fold(0, (m, loan) => max(m, loan.months));
  final totals = List.generate(
    horizon,
    (t) => loans.fold(0.0, (sum, loan) => sum + loan.total(t)),
  );

  return _Plan(
    price: price,
    downPayment: down,
    months: months,
    notary: notary,
    guarantee: guarantee,
    totalCost: _fixedCosts(input, price) + guarantee,
    ptz: ptz,
    loans: loans,
    totals: totals,
  );
}

double _annuity(double principal, double monthlyRate, int months) {
  if (months <= 0 || principal <= 0) return 0;
  if (monthlyRate == 0) return principal / months;
  return principal * monthlyRate / (1 - pow(1 + monthlyRate, -months));
}

/// Main loan payments K − others(t), K constant, so that the total stays
/// flat; months where the other loans alone exceed K pay nothing.
List<double> _smoothed(
  double principal,
  double monthlyRate,
  List<double> others,
) {
  final n = others.length;
  final discount = List.generate(
    n,
    (t) => pow(1 + monthlyRate, -(t + 1)).toDouble(),
  );
  final active = List.filled(n, true);
  var k = 0.0;
  for (var iteration = 0; iteration < 20; iteration++) {
    var weights = 0.0;
    var value = principal;
    for (var t = 0; t < n; t++) {
      if (!active[t]) continue;
      weights += discount[t];
      value += others[t] * discount[t];
    }
    k = weights > 0 ? value / weights : 0;
    var changed = false;
    for (var t = 0; t < n; t++) {
      final isActive = others[t] < k;
      if (isActive != active[t]) {
        active[t] = isActive;
        changed = true;
      }
    }
    if (!changed) break;
  }
  return [for (var t = 0; t < n; t++) active[t] ? k - others[t] : 0];
}

SimulationResult _result(
  SimulationInput input,
  _Plan plan, {
  bool feasible = true,
}) {
  final income = retainedIncome(input);
  final withholding = _withholdingRate(input);
  final tax = withholding * input.netMonthlyIncome;
  final monthly = plan.maxMonthly;
  final creditFees = input.bankFees + input.brokerFees;
  final fees = creditFees + plan.guarantee;
  final borrowed = plan.loans.fold(0.0, (sum, loan) => sum + loan.amount);
  final feeAmounts = {
    ..._feeAmounts(input, plan.price),
    Fee.guarantee: plan.guarantee,
  };
  final unfinanced =
      feeAmounts.entries
          .where((e) => input.unfinanced.contains(e.key))
          .fold(0.0, (sum, e) => sum + e.value) +
      input.extraFees
          .where((fee) => !fee.financed)
          .fold(0.0, (sum, fee) => sum + fee.amount);

  // Bank and broker fees on the first loan, the guarantee pro rata.
  LoanResult loanResult(int index, _Loan loan) {
    final share =
        (index == 0 ? creditFees : 0) +
        (borrowed > 0 ? plan.guarantee * loan.amount / borrowed : 0);
    final taeg = _apr(loan.amount - share, [
      for (var t = 0; t < loan.months; t++) loan.total(t),
    ]);
    final withoutInsurance = _apr(loan.amount - share, loan.payments);
    return LoanResult(
      kind: loan.kind,
      name: loan.name,
      amount: loan.amount,
      rate: loan.rate,
      months: loan.months,
      deferralMonths: loan.deferral,
      firstPayment: loan.payments.first,
      insuranceMonthly: loan.insurances.first,
      interest: loan.interest,
      insuranceTotal: loan.insuranceTotal,
      tiers: _tiers(loan.payments),
      insuranceRate: loan.insuranceRate,
      taeg: taeg,
      taea: taeg == null || withoutInsurance == null
          ? null
          : taeg - withoutInsurance,
    );
  }

  final resaleMonths = input.resaleYears * 12;
  double untilResale(double Function(_Loan) part) =>
      plan.loans.fold(0.0, (sum, loan) => sum + part(loan));
  final resale = resaleMonths <= 0
      ? null
      : Resale(
          months: resaleMonths,
          interest: untilResale((l) => l.interestUntil(resaleMonths)),
          insurance: untilResale((l) => l.insuranceUntil(resaleMonths)),
          fees: fees,
          remaining: untilResale((l) => l.balanceAfter(resaleMonths)),
          penalties: untilResale((l) => l.penaltyAfter(resaleMonths)),
          guaranteeRelease: input.guaranteeRelease,
          accountFees: input.accountFees * resaleMonths,
        );

  final totalInterest = plan.loans.fold(
    0.0,
    (sum, loan) => sum + loan.interest,
  );
  final totalInsurance = plan.loans.fold(
    0.0,
    (sum, loan) => sum + loan.insuranceTotal,
  );

  return SimulationResult(
    feasible: feasible,
    price: plan.price,
    downPayment: plan.downPayment,
    durationMonths: plan.months,
    notaryFees: plan.notary,
    guaranteeFees: plan.guarantee,
    bankFees: input.bankFees,
    brokerFees: input.brokerFees,
    works: input.works,
    agencyFees: input.agencyFees,
    condoCalls: input.condoCalls,
    fees: [
      for (final fee in Fee.values)
        FeeAmount(
          fee,
          '',
          feeAmounts[fee]!,
          financed: !input.unfinanced.contains(fee),
        ),
      for (final fee in input.extraFees)
        FeeAmount(null, fee.label, fee.amount, financed: fee.financed),
    ],
    unfinancedFees: unfinanced,
    totalCost: plan.totalCost,
    loans: [for (final (k, loan) in plan.loans.indexed) loanResult(k, loan)],
    tiers: _tiers(plan.totals),
    monthlyPayment: monthly,
    debtRatioBefore: income > 0
        ? (input.currentRent + input.otherLoans) / income
        : 0,
    debtRatioAfter: income > 0 ? (monthly + input.otherLoans) / income : 0,
    incomeTax: tax,
    withholdingRate: withholding,
    insuranceRate: _insuranceRate(input),
    residualBefore: income - tax - input.currentRent - input.otherLoans,
    residualAfter: income - tax - monthly - input.otherLoans,
    paymentJump: input.currentRent > 0 ? monthly - input.currentRent : 0,
    totalInterest: totalInterest,
    totalInsurance: totalInsurance,
    creditCost: totalInterest + totalInsurance + fees,
    taeg: borrowed > 0 ? _apr(borrowed - fees, plan.totals) : null,
    ptz: plan.ptz,
    resale: resale,
    accountFees: input.accountFees * plan.totals.length,
  );
}

/// Actuarial annual rate at which [flows] (one per month) are worth [net].
double? _apr(double net, List<double> flows) {
  if (net <= 0) return null;
  double value(double rate) {
    final monthly = pow(1 + rate, 1 / 12) - 1;
    var v = 0.0;
    var factor = 1.0;
    for (final flow in flows) {
      factor /= 1 + monthly;
      v += flow * factor;
    }
    return v;
  }

  var lo = 0.0;
  var hi = 1.0;
  if (value(lo) < net) return 0;
  for (var i = 0; i < 60; i++) {
    final mid = (lo + hi) / 2;
    value(mid) > net ? lo = mid : hi = mid;
  }
  return lo;
}

List<PaymentTier> _tiers(List<double> totals) {
  final tiers = <PaymentTier>[];
  for (var t = 0; t < totals.length; t++) {
    final amount = (totals[t] * 100).round() / 100;
    if (tiers.isNotEmpty && tiers.last.amount == amount) {
      tiers[tiers.length - 1] = PaymentTier(tiers.last.from, t + 1, amount);
    } else {
      tiers.add(PaymentTier(t + 1, t + 1, amount));
    }
  }
  return tiers;
}
