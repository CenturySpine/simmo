import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../shared/field_rows.dart';
import '../../../shared/number_field.dart';
import '../../../shared/section_card.dart';
import '../../simulation/domain/simulation_input.dart';
import '../../simulation/domain/simulation_result.dart';

/// What the loans cost if the property is sold before their end.
class ResaleCard extends StatelessWidget {
  const ResaleCard({
    super.key,
    required this.input,
    required this.result,
    required this.onChanged,
  });

  final SimulationInput input;
  final SimulationResult result;
  final ValueChanged<SimulationInput> onChanged;

  @override
  Widget build(BuildContext context) {
    final i = input;
    final resale = result.resale;
    String amount(double value) => euros(value, cents: true);
    return SectionCard(
      title: 'En cas de revente',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldRow(
            'Revente après',
            NumberField(
              value: i.resaleYears.toDouble(),
              suffix: 'ans',
              dense: true,
              onChanged: (v) => onChanged(i.copyWith(resaleYears: v.round())),
            ),
          ),
          AmountRow(
            'Levée de la garantie (hypothèque)',
            i.guaranteeRelease,
            (v) => onChanged(i.copyWith(guaranteeRelease: v)),
          ),
          if (resale != null) ...[
            const Divider(height: 24),
            ValueRow('Intérêts payés', amount(resale.interest)),
            ValueRow('Assurance payée', amount(resale.insurance)),
            ValueRow(
              'Frais (dossier, garantie, courtage)',
              amount(resale.fees),
            ),
            ValueRow(
              'Pénalités de remboursement anticipé',
              amount(resale.penalties),
            ),
            if (resale.guaranteeRelease > 0)
              ValueRow('Levée de la garantie', amount(resale.guaranteeRelease)),
            ValueRow('Coût total', amount(resale.total), strong: true),
            const SizedBox(height: 8),
            Text(
              'Capital restant à rembourser : ${euros(resale.remaining)}. '
              'Pénalités : 6 mois d’intérêts, 3 % du capital restant au plus.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
