import 'package:flutter/material.dart';

import '../../../shared/field_rows.dart';
import '../../../shared/number_field.dart';
import '../../../shared/section_card.dart';
import '../../simulation/domain/simulation_input.dart';
import '../../simulation/domain/simulation_result.dart';
import 'label_field.dart';

String feeLabel(Fee fee) => switch (fee) {
  Fee.notary => 'Frais de notaire',
  Fee.guarantee => 'Frais de garantie',
  Fee.bank => 'Frais de dossier',
  Fee.broker => 'Honoraires de courtage',
  Fee.agency => 'Frais d’agence',
  Fee.works => 'Travaux',
  Fee.condoCalls => 'Appels de fonds de copropriété',
};

/// Every cost besides the price, typed or estimated, each financed by the
/// loans or paid by the down payment.
class FeesCard extends StatelessWidget {
  const FeesCard({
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
    final text = Theme.of(context).textTheme;
    void financed(Fee fee, bool value) => onChanged(
      i.copyWith(
        unfinanced: value
            ? i.unfinanced.difference({fee})
            : {...i.unfinanced, fee},
      ),
    );
    Widget row(
      Fee fee,
      double value,
      ValueChanged<double> onAmount, {
      bool estimated = false,
      VoidCallback? onReset,
    }) => _FeeRow(
      label: Text(feeLabel(fee), style: text.bodyMedium),
      amount: NumberField(
        value: value,
        decimals: 2,
        dense: true,
        highlight: estimated,
        onChanged: onAmount,
      ),
      action: onReset == null
          ? null
          : IconButton(
              tooltip: 'Revenir à l’estimation',
              icon: const Icon(Icons.restart_alt, size: 20),
              onPressed: onReset,
            ),
      financed: !i.unfinanced.contains(fee),
      onFinanced: (v) => financed(fee, v),
    );
    void setExtra(int index, FeeLine line) =>
        onChanged(i.copyWith(extraFees: [...i.extraFees]..[index] = line));

    return SectionCard(
      title: 'Frais',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Text('Financé', style: text.labelMedium),
          ),
          row(
            Fee.notary,
            i.notaryFees ?? result.notaryFees,
            (v) => onChanged(i.copyWith(notaryFees: () => v)),
            estimated: i.notaryFees == null,
            onReset: i.notaryFees == null
                ? null
                : () => onChanged(i.copyWith(notaryFees: () => null)),
          ),
          row(
            Fee.guarantee,
            i.guaranteeFees ?? result.guaranteeFees,
            (v) => onChanged(i.copyWith(guaranteeFees: () => v)),
            estimated: i.guaranteeFees == null,
            onReset: i.guaranteeFees == null
                ? null
                : () => onChanged(i.copyWith(guaranteeFees: () => null)),
          ),
          row(Fee.bank, i.bankFees, (v) => onChanged(i.copyWith(bankFees: v))),
          row(
            Fee.broker,
            i.brokerFees,
            (v) => onChanged(i.copyWith(brokerFees: v)),
          ),
          row(
            Fee.agency,
            i.agencyFees,
            (v) => onChanged(i.copyWith(agencyFees: v)),
          ),
          row(Fee.works, i.works, (v) => onChanged(i.copyWith(works: v))),
          row(
            Fee.condoCalls,
            i.condoCalls,
            (v) => onChanged(i.copyWith(condoCalls: v)),
          ),
          for (final (k, line) in i.extraFees.indexed)
            _FeeRow(
              label: LabelField(
                text: line.label,
                hint: 'Libellé',
                onChanged: (v) => setExtra(k, line.copyWith(label: v)),
              ),
              action: IconButton(
                tooltip: 'Supprimer ce frais',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: () => onChanged(
                  i.copyWith(extraFees: [...i.extraFees]..removeAt(k)),
                ),
              ),
              amount: NumberField(
                value: line.amount,
                decimals: 2,
                dense: true,
                onChanged: (v) => setExtra(k, line.copyWith(amount: v)),
              ),
              financed: line.financed,
              onFinanced: (v) => setExtra(k, line.copyWith(financed: v)),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => onChanged(
                i.copyWith(extraFees: [...i.extraFees, const FeeLine()]),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un frais'),
            ),
          ),
          AmountRow(
            'Frais de compte et carte (par mois)',
            i.accountFees,
            (v) => onChanged(i.copyWith(accountFees: v)),
          ),
          Text(
            'Les frais estimés (en bleu) se corrigent à la main. Un frais non '
            'financé est payé par l’apport. Les frais de compte servent à comparer '
            'les offres.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _FeeRow extends StatelessWidget {
  const _FeeRow({
    required this.label,
    required this.amount,
    required this.financed,
    required this.onFinanced,
    this.action,
  });

  final Widget label;
  final Widget amount;
  final bool financed;
  final ValueChanged<bool> onFinanced;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: label),
          ?action,
          const SizedBox(width: 8),
          SizedBox(width: 130, child: amount),
          Tooltip(
            message: 'Financé par le prêt',
            child: Checkbox(
              value: financed,
              onChanged: (v) => onFinanced(v ?? true),
            ),
          ),
        ],
      ),
    );
  }
}
