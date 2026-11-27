import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/section_card.dart';
import '../../financing/ui/fees_card.dart';
import '../domain/budget.dart';
import '../domain/ptz.dart';
import '../domain/simulation_input.dart';
import '../domain/simulation_result.dart';
import 'debt_ratio_color.dart';

/// Headline figure, key metrics and alerts.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.input, required this.result});

  final SimulationInput input;
  final SimulationResult result;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = result;
    // Computed values first, in the order of the input panel.
    final figures = {
      MainField.price: ('Prix du bien', euros(r.price)),
      MainField.downPayment: ('Apport', euros(r.downPayment)),
      MainField.loan: ('Montant emprunté', euros(r.borrowed)),
      MainField.duration: ('Durée', durationLabel(r.durationMonths)),
      MainField.payment: (
        'Mensualité totale',
        euros(r.monthlyPayment, cents: true),
      ),
    };
    final heroes = [
      for (final e in figures.entries)
        if (input.computed.contains(e.key)) e.value,
    ];
    final taeg = r.taeg;
    final ratioColor = debtRatioColor(r.debtRatioAfter);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 40,
            runSpacing: 12,
            children: [
              for (final (label, value) in heroes)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: text.labelMedium),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: text.headlineLarge?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 28,
            runSpacing: 16,
            children: [
              for (final e in figures.entries)
                if (!input.computed.contains(e.key))
                  _Metric(e.value.$1, e.value.$2),
              _Metric('Coût du crédit', euros(r.creditCost)),
              _Metric('TAEG', taeg == null ? '—' : percent(taeg)),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Taux d’endettement', style: text.titleSmall),
              ),
              Text(
                percent(r.debtRatioAfter),
                style: text.titleLarge?.copyWith(color: ratioColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              // 35% sits at 70% of the bar.
              value: (r.debtRatioAfter / 0.5).clamp(0, 1),
              minHeight: 8,
              color: ratioColor,
              backgroundColor: AppColors.surfaceMuted,
            ),
          ),
          if (!r.feasible) ...[
            const SizedBox(height: 12),
            const _Alert('Aucune valeur ne tient avec ces paramètres'),
          ],
        ],
      ),
    );
  }
}

/// Financing plan, loans, tiers and key figures.
class LoanDetails extends StatelessWidget {
  const LoanDetails({super.key, required this.result});

  final SimulationResult result;

  @override
  Widget build(BuildContext context) {
    final r = result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _FinancingPlan(r),
        _Loans(r),
        if (r.tiers.length > 1)
          SectionCard(
            title: 'Paliers',
            child: Column(
              children: [
                for (final tier in r.tiers)
                  ValueRow(
                    'Mois ${tier.from} à ${tier.to}',
                    euros(tier.amount, cents: true),
                  ),
              ],
            ),
          ),
        SectionCard(
          title: 'Chiffres clés',
          child: Column(
            children: [
              ValueRow('Endettement avant projet', percent(r.debtRatioBefore)),
              ValueRow(
                'Endettement après projet',
                percent(r.debtRatioAfter),
                color: debtRatioColor(r.debtRatioAfter),
              ),
              ValueRow(
                'Reste à vivre avant projet',
                euros(r.residualBefore, cents: true),
              ),
              ValueRow(
                'Reste à vivre après projet',
                euros(r.residualAfter, cents: true),
              ),
              if (r.paymentJump != 0)
                ValueRow('Saut de charge', euros(r.paymentJump, cents: true)),
              ValueRow(
                'Impôt sur le revenu retenu',
                '${euros(r.incomeTax, cents: true)} / mois',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Monthly housing cost today and after the purchase, all included.
class BudgetCard extends StatelessWidget {
  const BudgetCard({super.key, required this.input, required this.result});

  final SimulationInput input;
  final SimulationResult result;

  @override
  Widget build(BuildContext context) {
    final b = housingBudget(input, result);
    String amount(double value) => value == 0 ? '—' : euros(value);
    return SectionCard(
      title: 'Budget mensuel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ColumnsRow.header(['Aujourd’hui', 'Après achat']),
          ColumnsRow('Loyer ou mensualité', [
            amount(b.rent),
            amount(b.payment),
          ]),
          ColumnsRow('Charges de copropriété', ['—', amount(b.condoFees)]),
          ColumnsRow('Taxe foncière', ['—', amount(b.propertyTax)]),
          ColumnsRow('Autres frais', [
            amount(b.currentUtilities),
            amount(b.utilities),
          ]),
          ColumnsRow('Épargne travaux de copro', ['—', amount(b.worksSaving)]),
          const Divider(height: 16),
          ColumnsRow('Total logement', [
            euros(b.totalBefore),
            euros(b.totalAfter),
          ], strong: true),
          const Divider(height: 16),
          ColumnsRow('Revenus', [euros(b.income), euros(b.income)]),
          ColumnsRow('Impôt sur le revenu', [
            euros(-b.incomeTax),
            euros(-b.incomeTax),
          ]),
          if (b.otherLoans > 0)
            ColumnsRow('Autres crédits', [
              euros(-b.otherLoans),
              euros(-b.otherLoans),
            ]),
          ColumnsRow('Reste à vivre', [
            euros(b.residualBefore),
            euros(b.residualAfter),
          ], strong: true),
          const SizedBox(height: 8),
          Text(
            'Reste à vivre : revenus, moins impôt, autres crédits et total '
            'logement. La banque ne compte que la mensualité.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// The asking, offer and maximum prices ([fields]) and their monthly effect.
class NegotiationCard extends StatelessWidget {
  const NegotiationCard({
    super.key,
    required this.input,
    required this.result,
    required this.fields,
  });

  final SimulationInput input;
  final SimulationResult result;
  final Widget fields;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final prices = [
      ('Votre offre', input.offerPrice),
      ('Votre plafond', input.maxPrice),
      ('Prix affiché', input.askingPrice),
    ].where((p) => p.$2 > 0);
    return SectionCard(
      title: 'Négociation',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fields,
          if (prices.isNotEmpty) ...[
            const Divider(height: 24),
            const ColumnsRow.header(['Mensualité', 'Reste à vivre']),
            for (final (label, price) in prices)
              _priceRow(label, atPrice(input, r, price)),
          ],
          const SizedBox(height: 8),
          Text(
            'Chaque 1 000 € de plus sur le prix : '
            '+${euros(costPerThousand(input, r), cents: true)} par mois, '
            'à apport et durée égaux.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _priceRow(String label, SimulationResult at) => ColumnsRow(label, [
    euros(at.monthlyPayment),
    euros(housingBudget(input, at).residualAfter),
  ], note: _withPerSqm(at.price, input.surface));
}

/// `279 000 €`, with the price per m² when the surface is known.
String _withPerSqm(double price, double surface) =>
    surface > 0 ? '${euros(price)} · ${perSqm(price / surface)}' : euros(price);

String loanName(LoanResult loan) => switch (loan.kind) {
  LoanKind.main => 'Prêt principal',
  LoanKind.ptz => 'Prêt à taux zéro',
  LoanKind.actionLogement => 'Prêt Action Logement',
  LoanKind.other => loan.name.isEmpty ? 'Autre prêt' : loan.name,
};

String ptzReasonLabel(PtzReason reason) => switch (reason) {
  PtzReason.notFirstTimeBuyer => 'réservé aux primo-accédants',
  PtzReason.existingZone => 'ancien hors zones B2 et C',
  PtzReason.existingWorks => 'travaux inférieurs à 25 % du coût',
  PtzReason.income => 'revenus au-dessus du plafond',
  PtzReason.eligible || PtzReason.disabled => '',
};

/// Costs, financed or not, then the down payment and the loans, as banks
/// present it.
class _FinancingPlan extends StatelessWidget {
  const _FinancingPlan(this.r);

  final SimulationResult r;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fees = r.fees.where((fee) => fee.amount != 0);
    final unfinanced = fees.where((fee) => !fee.financed).toList();
    Widget group(String title) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Text(title, style: text.labelMedium),
    );
    Widget fee(FeeAmount fee) => ValueRow(
      fee.kind == null
          ? (fee.label.isEmpty ? 'Autre frais' : fee.label)
          : feeLabel(fee.kind!),
      euros(fee.amount, cents: true),
    );
    return SectionCard(
      title: 'Plan de financement',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueRow('Prix du bien', euros(r.price)),
          if (unfinanced.isNotEmpty) group('Frais financés'),
          for (final f in fees)
            if (f.financed) fee(f),
          if (unfinanced.isNotEmpty) ...[
            group('Frais payés par l’apport'),
            for (final f in unfinanced) fee(f),
          ],
          ValueRow('Coût total', euros(r.totalCost, cents: true), strong: true),
          const Divider(height: 24),
          ValueRow(
            'Apport (${(r.downPaymentShare * 100).round()} %)',
            euros(r.downPayment),
          ),
          if (r.unfinancedFees > 0)
            ValueRow(
              'Dont frais non financés',
              euros(r.unfinancedFees, cents: true),
            ),
          for (final loan in r.loans)
            ValueRow(
              loan.kind == LoanKind.ptz
                  ? 'Prêt à taux zéro (tranche ${r.ptz.tranche})'
                  : loanName(loan),
              euros(loan.amount, cents: true),
            ),
          ValueRow(
            'Total emprunté',
            euros(r.borrowed, cents: true),
            strong: true,
          ),
          if (!r.ptz.eligible && r.ptz.reason != PtzReason.disabled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'PTZ non éligible : ${ptzReasonLabel(r.ptz.reason)}',
                style: text.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _Loans extends StatelessWidget {
  const _Loans(this.r);

  final SimulationResult r;

  @override
  Widget build(BuildContext context) {
    String rate(double? value) => value == null ? '—' : percent(value);
    return SectionCard(
      title: 'Crédit',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final loan in r.loans) ...[
            if (r.loans.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  loanName(loan),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ValueRow('Montant', euros(loan.amount, cents: true)),
            ValueRow('Taux', percent(loan.rate)),
            ValueRow(
              'Durée',
              loan.deferralMonths > 0
                  ? '${durationLabel(loan.months)} dont ${durationLabel(loan.deferralMonths)} de différé'
                  : durationLabel(loan.months),
            ),
            if (loan.deferralMonths == 0 && loan.tiers.length > 1)
              for (final tier in loan.tiers)
                ValueRow(
                  'Mois ${tier.from} à ${tier.to}, hors assurance',
                  euros(tier.amount, cents: true),
                )
            else
              ValueRow(
                loan.deferralMonths > 0
                    ? 'Mensualité après différé'
                    : 'Mensualité hors assurance',
                euros(
                  loan.deferralMonths > 0
                      ? loan.amount / (loan.months - loan.deferralMonths)
                      : loan.firstPayment,
                  cents: true,
                ),
              ),
            ValueRow(
              'Assurance (${percent(loan.insuranceRate)})',
              euros(loan.insuranceMonthly, cents: true),
            ),
            ValueRow('TAEG', rate(loan.taeg)),
            ValueRow(
              'Assurance sur la durée',
              euros(loan.insuranceTotal, cents: true),
            ),
            ValueRow('Dont assurance (TAEA)', rate(loan.taea)),
            const Divider(height: 24),
          ],
          if (r.loans.length > 1) ...[
            ValueRow('Taux moyen', percent(r.averageRate)),
            ValueRow('TAEG de l’ensemble', rate(r.taeg)),
          ],
          ValueRow('Total des intérêts', euros(r.totalInterest, cents: true)),
          ValueRow('Total assurance', euros(r.totalInsurance, cents: true)),
          ValueRow(
            'Coût total (frais inclus)',
            euros(r.creditCost, cents: true),
            strong: true,
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: text.bodySmall),
        const SizedBox(height: 2),
        Text(value, style: text.titleMedium),
      ],
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.dangerContainer,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline,
              size: 18,
              color: AppColors.onDangerContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.onDangerContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
