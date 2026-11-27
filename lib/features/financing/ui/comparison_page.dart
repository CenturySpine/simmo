import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../shared/section_card.dart';
import '../../simulation/domain/project.dart';
import '../../simulation/domain/simulation_result.dart';
import '../../simulation/domain/simulator.dart';
import 'plan_bar.dart';

/// The financing plans of a project side by side: what each borrows, costs
/// over its whole length and on a resale.
class ComparisonPage extends StatelessWidget {
  const ComparisonPage({
    super.key,
    required this.project,
    required this.onChanged,
  });

  final Project project;
  final ValueChanged<Project> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final plans = project.plans;
    if (plans.length < 2) {
      return SectionCard(
        title: 'Comparaison des plans',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Text(
              'Créez un plan par offre de banque dans « Financement », puis '
              'comparez-les ici.',
              style: text.bodyMedium,
            ),
            FilledButton.icon(
              onPressed: () => onChanged(project.withNewPlan()),
              icon: const Icon(Icons.add),
              label: const Text('Nouveau plan'),
            ),
          ],
        ),
      );
    }

    final names = [for (final p in plans) planLabel(p)];
    final results = [for (final p in plans) simulate(p.input)];
    double fees(SimulationResult r) =>
        r.bankFees + r.brokerFees + r.guaranteeFees;
    final totals = [for (final r in results) r.creditCost + r.accountFees];
    final resales = [for (final r in results) r.resale];
    final withAccount = results.any((r) => r.accountFees > 0);

    List<String> each(String Function(SimulationResult) value) => [
      for (final r in results) value(r),
    ];
    String rate(double? value) => value == null ? '—' : percent(value);

    return SectionCard(
      title: 'Comparaison des plans',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Row('', names, header: true),
          const _Group('Financement'),
          _Row('Prix du bien', each((r) => euros(r.price))),
          _Row('Montant emprunté', each((r) => euros(r.borrowed))),
          _Row('Apport', each((r) => euros(r.downPayment))),
          _Row('Taux moyen', each((r) => percent(r.averageRate))),
          _Row('TAEG', each((r) => rate(r.taeg))),
          _Row('Durée', each((r) => durationLabel(r.durationMonths))),
          _Row(
            'Mensualité la plus haute',
            each((r) => euros(r.monthlyPayment, cents: true)),
          ),
          _Row('Endettement', each((r) => percent(r.debtRatioAfter))),
          const _Group('Coût sur la durée'),
          _Row('Intérêts', each((r) => euros(r.totalInterest))),
          _Row('Assurance', each((r) => euros(r.totalInsurance))),
          _Row(
            'Frais (dossier, garantie, courtage)',
            each((r) => euros(fees(r))),
          ),
          if (withAccount)
            _Row('Frais de compte', each((r) => euros(r.accountFees))),
          _Row('Coût total', [for (final t in totals) euros(t)], strong: true),
          if (resales.any((r) => r != null)) ...[
            const _Group('En cas de revente'),
            _Row('Après', [
              for (final r in resales)
                r == null ? '—' : durationLabel(r.months),
            ]),
            _Row('Coût total', [
              for (final r in resales) r == null ? '—' : euros(r.total),
            ], strong: true),
          ],
          const SizedBox(height: 12),
          Text(
            _cheapest('Sur la durée', names, totals),
            style: text.bodyMedium,
          ),
          if (resales.every((r) => r != null) &&
              resales.map((r) => r!.months).toSet().length == 1) ...[
            const SizedBox(height: 4),
            Text(
              _cheapest(
                'En cas de revente après ${durationLabel(resales.first!.months)}',
                names,
                [for (final r in resales) r!.total],
              ),
              style: text.bodyMedium,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Coût : intérêts, assurance, frais et frais de compte. Revente : '
            'ce qui est payé jusque-là, plus les pénalités et la levée de '
            'garantie. Chaque plan se règle dans « Financement ».',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// « X » costs the least, and by how much against the next one.
String _cheapest(String when, List<String> names, List<double> costs) {
  final order = [for (var i = 0; i < costs.length; i++) i]
    ..sort((a, b) => costs[a].compareTo(costs[b]));
  final gap = costs[order[1]] - costs[order[0]];
  if (gap < 1) return '$when, les plans coûtent autant.';
  return '$when, « ${names[order[0]]} » coûte ${euros(gap)} de moins que '
      '« ${names[order[1]]} ».';
}

class _Group extends StatelessWidget {
  const _Group(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// A label, then one value per plan, in columns of equal width.
class _Row extends StatelessWidget {
  const _Row(
    this.label,
    this.values, {
    this.strong = false,
    this.header = false,
  });

  final String label;
  final List<String> values;
  final bool strong;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = header
        ? text.labelLarge
        : strong
        ? text.titleSmall
        : text.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: strong
                  ? text.titleSmall
                  : text.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
          for (final value in values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: header
                    ? Text(value, textAlign: TextAlign.end, style: style)
                    // One line: a wider value shrinks rather than wraps.
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(value, style: style),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
