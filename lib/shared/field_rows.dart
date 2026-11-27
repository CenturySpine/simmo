import 'package:flutter/material.dart';

import 'number_field.dart';

/// The title of a group of rows, in small capitals.
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class FieldRow extends StatelessWidget {
  const FieldRow(this.label, this.child, {super.key, this.trailing});

  final String label;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          ?trailing,
          const SizedBox(width: 8),
          SizedBox(width: 140, child: child),
        ],
      ),
    );
  }
}

/// A value computed by the simulator unless the user types one; the reset
/// button brings the computed value back.
class AutoRow extends StatelessWidget {
  const AutoRow(
    this.label, {
    super.key,
    required this.typed,
    required this.computed,
    required this.onChanged,
    this.scale = 1,
    this.decimals = 0,
    this.suffix = '€',
  });

  final String label;
  final double? typed;
  final double computed;
  final ValueChanged<double?> onChanged;
  final double scale;
  final int decimals;
  final String suffix;

  @override
  Widget build(BuildContext context) => FieldRow(
    label,
    NumberField(
      value: typed ?? computed,
      scale: scale,
      decimals: decimals,
      suffix: suffix,
      dense: true,
      highlight: typed == null,
      onChanged: onChanged,
    ),
    trailing: typed == null
        ? null
        : IconButton(
            tooltip: 'Revenir à la valeur calculée',
            icon: const Icon(Icons.restart_alt, size: 20),
            onPressed: () => onChanged(null),
          ),
  );
}

class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.value, this.onChanged, {super.key});

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => FieldRow(
    label,
    NumberField(value: value, dense: true, onChanged: onChanged),
  );
}

class RateRow extends StatelessWidget {
  const RateRow(
    this.label,
    this.value,
    this.onChanged, {
    super.key,
    this.decimals = 2,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final int decimals;

  @override
  Widget build(BuildContext context) => FieldRow(
    label,
    NumberField(
      value: value,
      scale: 100,
      decimals: decimals,
      suffix: '%',
      dense: true,
      onChanged: onChanged,
    ),
  );
}

class ToggleRow extends StatelessWidget {
  const ToggleRow(this.label, this.value, this.onChanged, {super.key});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow(
    this.label,
    this.options,
    this.selected,
    this.onChanged, {
    super.key,
  });

  final String label;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 6),
          SegmentedButton<T>(
            segments: [
              for (final entry in options.entries)
                ButtonSegment(value: entry.key, label: Text(entry.value)),
            ],
            selected: {selected},
            showSelectedIcon: false,
            onSelectionChanged: (s) => onChanged(s.first),
          ),
        ],
      ),
    );
  }
}
