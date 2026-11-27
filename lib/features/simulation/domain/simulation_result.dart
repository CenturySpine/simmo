import 'ptz.dart';
import 'simulation_input.dart';

/// [other]: one of [SimulationInput.extraLoans].
enum LoanKind { main, ptz, actionLogement, other }

/// A cost of the operation: one of [Fee], or a line the user added ([label]).
class FeeAmount {
  const FeeAmount(this.kind, this.label, this.amount, {required this.financed});

  final Fee? kind;
  final String label;
  final double amount;
  final bool financed;
}

class LoanResult {
  const LoanResult({
    required this.kind,
    this.name = '',
    required this.amount,
    required this.rate,
    required this.months,
    required this.deferralMonths,
    required this.firstPayment,
    required this.insuranceMonthly,
    required this.interest,
    required this.insuranceTotal,
    required this.tiers,
    required this.insuranceRate,
    required this.taeg,
    required this.taea,
  });

  final LoanKind kind;

  /// As typed, for [LoanKind.other].
  final String name;
  final double amount;
  final double rate;

  /// Total duration, deferral included.
  final int months;
  final int deferralMonths;

  /// Credit part of the first monthly payment (0 during a deferral).
  final double firstPayment;
  final double insuranceMonthly;
  final double interest;
  final double insuranceTotal;

  /// Credit part of the payment by period (several when smoothed).
  final List<PaymentTier> tiers;

  /// Insurance rate on the initial capital.
  final double insuranceRate;

  /// APR of this loan, insurance and its share of the credit fees included
  /// (bank and broker fees on the first loan, the guarantee pro rata).
  final double? taeg;

  /// Insurance part of [taeg] (TAEA).
  final double? taea;
}

/// What the loans cost if the property is sold after [months]: interest and
/// insurance paid until then, credit fees, early repayment penalties and the
/// guarantee release.
class Resale {
  const Resale({
    required this.months,
    required this.interest,
    required this.insurance,
    required this.fees,
    required this.remaining,
    required this.penalties,
    required this.guaranteeRelease,
    this.accountFees = 0,
  });

  final int months;
  final double interest;
  final double insurance;

  /// Bank, broker and guarantee fees.
  final double fees;

  /// Capital repaid on the sale.
  final double remaining;
  final double penalties;
  final double guaranteeRelease;

  /// Bank account fees paid until the sale.
  final double accountFees;

  double get total =>
      interest + insurance + fees + penalties + guaranteeRelease + accountFees;
}

/// Months [from] to [to] (1-based, inclusive) pay [amount] in total.
class PaymentTier {
  const PaymentTier(this.from, this.to, this.amount);

  final int from;
  final int to;
  final double amount;
}

class SimulationResult {
  const SimulationResult({
    required this.feasible,
    required this.price,
    required this.downPayment,
    required this.durationMonths,
    required this.notaryFees,
    required this.guaranteeFees,
    required this.bankFees,
    required this.brokerFees,
    required this.works,
    required this.agencyFees,
    required this.condoCalls,
    required this.fees,
    required this.unfinancedFees,
    required this.totalCost,
    required this.loans,
    required this.tiers,
    required this.monthlyPayment,
    required this.debtRatioBefore,
    required this.debtRatioAfter,
    required this.incomeTax,
    required this.withholdingRate,
    required this.insuranceRate,
    required this.residualBefore,
    required this.residualAfter,
    required this.paymentJump,
    required this.totalInterest,
    required this.totalInsurance,
    required this.creditCost,
    required this.taeg,
    required this.ptz,
    this.resale,
    this.accountFees = 0,
  });

  /// False when no value of the solved parameter meets the target effort.
  final bool feasible;
  final double price;
  final double downPayment;
  final int durationMonths;
  final double notaryFees;
  final double guaranteeFees;
  final double bankFees;
  final double brokerFees;
  final double works;
  final double agencyFees;

  /// Co-ownership calls for funds left to the buyer.
  final double condoCalls;

  /// Every cost besides the price, in display order.
  final List<FeeAmount> fees;

  /// Fees paid by the down payment.
  final double unfinancedFees;

  /// Everything to finance: price, notary, fees, guarantee, works, agency,
  /// co-ownership calls.
  final double totalCost;
  final List<LoanResult> loans;
  final List<PaymentTier> tiers;

  /// Highest total monthly payment (all loans, insurance included).
  final double monthlyPayment;
  final double debtRatioBefore;
  final double debtRatioAfter;

  /// Monthly income tax withheld.
  final double incomeTax;
  final double withholdingRate;

  /// Borrower insurance rate applied (typed or usual for the age).
  final double insuranceRate;

  /// Income left after tax, rent or loans, before and after the project.
  final double residualBefore;
  final double residualAfter;

  /// New monthly payment minus current rent (0 without rent).
  final double paymentJump;
  final double totalInterest;
  final double totalInsurance;

  /// Interest + insurance + bank, broker and guarantee fees.
  final double creditCost;

  /// APR of all the loans together (credit fees and insurance included),
  /// null without a loan.
  final double? taeg;
  final PtzOutcome ptz;

  /// Null when no resale is studied.
  final Resale? resale;

  /// Bank account fees over the loans.
  final double accountFees;

  /// Rates weighted by amount and duration, as banks quote it.
  double get averageRate {
    final weight = loans.fold(0.0, (s, l) => s + l.amount * l.months);
    return weight > 0
        ? loans.fold(0.0, (s, l) => s + l.rate * l.amount * l.months) / weight
        : 0;
  }

  double get borrowed => loans.fold(0, (sum, loan) => sum + loan.amount);
  double get downPaymentShare => totalCost > 0 ? downPayment / totalCost : 0;
  LoanResult? get mainLoan =>
      loans.where((loan) => loan.kind == LoanKind.main).firstOrNull;
}
