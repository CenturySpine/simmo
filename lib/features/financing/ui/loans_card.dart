import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../shared/field_rows.dart';
import '../../../shared/number_field.dart';
import '../../../shared/section_card.dart';
import '../../simulation/domain/simulation_input.dart';
import '../../simulation/domain/simulation_result.dart';
import '../../simulation/ui/results.dart';
import 'label_field.dart';

/// The loans: the main one, which adjusts to the need, then the PTZ, Action
/// Logement and the loans the user adds, each with its rate and insurance.
class LoansCard extends StatefulWidget {
  const LoansCard({
    super.key,
    required this.input,
    required this.result,
    required this.onChanged,
  });

  final SimulationInput input;
  final SimulationResult result;
  final ValueChanged<SimulationInput> onChanged;

  @override
  State<LoansCard> createState() => _LoansCardState();
}

class _LoansCardState extends State<LoansCard> {
  /// Action Logement added, its amount still to type.
  var _actionLogement = false;

  @override
  Widget build(BuildContext context) {
    final i = widget.input;
    final r = widget.result;
    final onChanged = widget.onChanged;
    final text = Theme.of(context).textTheme;
    final showActionLogement = i.actionLogement > 0 || _actionLogement;
    final ptz = r.loans.where((l) => l.kind == LoanKind.ptz).firstOrNull;
    void setLoan(int index, LoanLine line) =>
        onChanged(i.copyWith(extraLoans: [...i.extraLoans]..[index] = line));
    Widget insurance(
      double? typed,
      ValueChanged<double?> onRate, {
      double? computed,
    }) => AutoRow(
      'Assurance (taux annuel)',
      typed: typed,
      computed: computed ?? r.insuranceRate,
      scale: 100,
      decimals: 3,
      suffix: '%',
      onChanged: onRate,
    );

    return SectionCard(
      title: 'Prêts',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(
            title: Text('Prêt principal', style: text.titleSmall),
            note:
                '${euros(r.mainLoan?.amount ?? 0)} sur '
                '${durationLabel(i.durationMonths)}, ajusté au besoin',
          ),
          RateRow('Taux', i.rate, (v) => onChanged(i.copyWith(rate: v))),
          insurance(
            i.insuranceRate,
            (v) => onChanged(i.copyWith(insuranceRate: () => v)),
            // On the remaining capital, the usual rate is raised to cost as
            // much.
            computed: r.mainLoan?.insuranceRate,
          ),
          ToggleRow(
            'Sur le capital restant dû',
            i.insuranceOnBalance,
            (v) => onChanged(i.copyWith(insuranceOnBalance: v)),
          ),
          if (i.ptzEnabled) ...[
            const Divider(height: 24),
            _Heading(
              title: Text('Prêt à taux zéro', style: text.titleSmall),
              note: ptz != null
                  ? '${euros(ptz.amount)}, calculé selon vos revenus et la zone'
                  : r.ptz.eligible
                  ? 'Aucun montant pour ce projet'
                  : 'Non éligible : ${ptzReasonLabel(r.ptz.reason)}',
              onRemove: () => onChanged(i.copyWith(ptzEnabled: false)),
            ),
          ],
          if (showActionLogement) ...[
            const Divider(height: 24),
            _Heading(
              title: Text('Prêt Action Logement', style: text.titleSmall),
              note: 'À 1 %, 30 000 € au plus',
              onRemove: () {
                setState(() => _actionLogement = false);
                onChanged(i.copyWith(actionLogement: 0));
              },
            ),
            AmountRow(
              'Montant',
              i.actionLogement,
              (v) => onChanged(i.copyWith(actionLogement: v)),
            ),
          ],
          for (final (k, line) in i.extraLoans.indexed) ...[
            const Divider(height: 24),
            _Heading(
              title: LabelField(
                text: line.name,
                hint: 'Nom du prêt',
                onChanged: (v) => setLoan(k, line.copyWith(name: v)),
              ),
              onRemove: () => onChanged(
                i.copyWith(extraLoans: [...i.extraLoans]..removeAt(k)),
              ),
            ),
            AmountRow(
              'Montant',
              line.amount,
              (v) => setLoan(k, line.copyWith(amount: v)),
            ),
            RateRow(
              'Taux',
              line.rate,
              (v) => setLoan(k, line.copyWith(rate: v)),
            ),
            FieldRow(
              'Durée',
              NumberField(
                value: line.months.toDouble(),
                suffix: 'mois',
                dense: true,
                onChanged: (v) => setLoan(k, line.copyWith(months: v.round())),
              ),
            ),
            ToggleRow(
              'Taux actuariel (épargne logement)',
              line.actuarial,
              (v) => setLoan(k, line.copyWith(actuarial: v)),
            ),
            insurance(
              line.insuranceRate,
              (v) => setLoan(k, line.copyWith(insuranceRate: () => v)),
            ),
            ToggleRow(
              'Sur le capital restant dû',
              line.insuranceOnBalance,
              (v) => setLoan(k, line.copyWith(insuranceOnBalance: v)),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: MenuAnchor(
              menuChildren: [
                if (!i.ptzEnabled)
                  MenuItemButton(
                    onPressed: () => onChanged(i.copyWith(ptzEnabled: true)),
                    child: const Text('Prêt à taux zéro'),
                  ),
                if (!showActionLogement)
                  MenuItemButton(
                    onPressed: () => setState(() => _actionLogement = true),
                    child: const Text('Prêt Action Logement'),
                  ),
                for (final (name, months, actuarial) in [
                  ('Prêt épargne logement', 60, true),
                  ('Autre prêt', i.durationMonths, false),
                ])
                  MenuItemButton(
                    onPressed: () => onChanged(
                      i.copyWith(
                        extraLoans: [
                          ...i.extraLoans,
                          LoanLine(
                            name: name,
                            rate: i.rate,
                            months: months,
                            actuarial: actuarial,
                          ),
                        ],
                      ),
                    ),
                    child: Text(name),
                  ),
              ],
              builder: (context, controller, _) => TextButton.icon(
                onPressed: () =>
                    controller.isOpen ? controller.close() : controller.open(),
                icon: const Icon(Icons.add),
                label: const Text('Ajouter un prêt'),
              ),
            ),
          ),
          if (r.loans.length > 1)
            ToggleRow(
              'Lisser les mensualités',
              i.smoothing,
              (v) => onChanged(i.copyWith(smoothing: v)),
            ),
          if (r.loans.length > 1 && i.smoothing)
            AutoRow(
              'Premier palier du prêt principal',
              typed: i.firstTierPayment,
              computed: r.mainLoan?.tiers.first.amount ?? 0,
              decimals: 2,
              onChanged: (v) =>
                  onChanged(i.copyWith(firstTierPayment: () => v)),
            ),
          const GroupLabel('Assurance emprunteur'),
          ChoiceRow<bool>(
            'Contrat',
            const {true: 'Banque (groupe)', false: 'Délégation'},
            i.bankInsurance,
            (v) => onChanged(i.copyWith(bankInsurance: v)),
          ),
          RateRow(
            'Quotité assurée (totale)',
            i.insuranceCoverage,
            (v) => onChanged(i.copyWith(insuranceCoverage: v)),
            decimals: 0,
          ),
        ],
      ),
    );
  }
}

/// A loan's name, a line under it, and its delete button.
class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.note, this.onRemove});

  final Widget title;
  final String? note;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    final onRemove = this.onRemove;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                if (note != null)
                  Text(note, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Supprimer ce prêt',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}
