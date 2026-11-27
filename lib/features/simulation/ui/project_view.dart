import 'dart:math';

import 'package:flutter/material.dart';

import '../../../shared/section_card.dart';
import '../../financing/ui/comparison_page.dart';
import '../../financing/ui/fees_card.dart';
import '../../financing/ui/loans_card.dart';
import '../../financing/ui/plan_bar.dart';
import '../../financing/ui/resale_card.dart';
import '../domain/project.dart';
import '../domain/rules.dart';
import '../domain/simulation_input.dart';
import '../domain/simulation_result.dart';
import '../domain/simulator.dart';
import 'advanced_params.dart';
import 'main_params.dart';
import 'nearby_sales_card.dart';
import 'results.dart';

/// The pages of a project, in menu order.
enum ProjectSection {
  financing('Financement', Icons.calculate_outlined),
  comparison('Comparaison', Icons.compare_arrows),
  property('Le bien', Icons.house_outlined),
  budget('Budget', Icons.account_balance_wallet_outlined);

  const ProjectSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// One page of a project, recomputed on every change.
class ProjectView extends StatelessWidget {
  const ProjectView({
    super.key,
    required this.project,
    required this.section,
    required this.onChanged,
    required this.wide,
  });

  final Project project;
  final ProjectSection section;
  final ValueChanged<Project> onChanged;

  /// Inputs and results side by side.
  final bool wide;

  SimulationInput get _input => project.input;

  void _set(SimulationInput input) => onChanged(project.withShown(input));

  void _edit(MainField field, SimulationInput edited) {
    final previous = simulate(_input);
    final typed = [...project.typed.where((f) => f != field), field];
    final computed = pickComputed(typed);
    // Parameters that stop being computed keep their last computed value,
    // so nothing jumps.
    var input = edited;
    for (final f in _input.computed.difference(computed)) {
      if (f != field) input = _keep(input, f, previous);
    }
    onChanged(project.withShown(input.copyWith(computed: computed), typed));
  }

  SimulationInput _keep(
    SimulationInput i,
    MainField field,
    SimulationResult r,
  ) => switch (field) {
    MainField.price => i.copyWith(price: r.price),
    MainField.downPayment => i.copyWith(downPayment: r.downPayment),
    MainField.loan => i.copyWith(loanAmount: r.borrowed),
    MainField.duration => i.copyWith(durationMonths: r.durationMonths),
    MainField.payment => switch (i.effortMode) {
      EffortMode.payment => i.copyWith(monthlyPayment: r.monthlyPayment),
      EffortMode.allIn => i.copyWith(
        housingBudget: r.monthlyPayment + i.runningCosts,
      ),
      EffortMode.debtRatio => i.copyWith(debtRatio: r.debtRatioAfter),
    },
  };

  /// Converts the effort to the other unit without changing it.
  void _effortMode(EffortMode mode) {
    final i = _input.copyWith(effortMode: mode);
    final target = max(0.0, targetMonthly(_input));
    final income = retainedIncome(i);
    _set(switch (mode) {
      EffortMode.payment => i.copyWith(monthlyPayment: target.roundToDouble()),
      EffortMode.allIn => i.copyWith(
        housingBudget: (target + i.runningCosts).roundToDouble(),
      ),
      EffortMode.debtRatio => i.copyWith(
        debtRatio: income > 0
            ? ((target + i.otherLoans) / income).clamp(
                minDebtRatio,
                maxDebtRatio,
              )
            : Rules.debtRatioLimit,
      ),
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = simulate(_input);
    return switch (section) {
      ProjectSection.financing => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          PlanBar(project: project, onChanged: onChanged),
          _Columns(
            wide: wide,
            lead: SummaryCard(input: _input, result: result),
            inputs: [
              MainParams(
                input: _input,
                result: result,
                onEdit: _edit,
                onChanged: _set,
                onEffortMode: _effortMode,
              ),
              FeesCard(input: _input, result: result, onChanged: _set),
              LoansCard(input: _input, result: result, onChanged: _set),
            ],
            results: [
              LoanDetails(result: result),
              ResaleCard(input: _input, result: result, onChanged: _set),
            ],
          ),
        ],
      ),
      ProjectSection.comparison => ComparisonPage(
        project: project,
        onChanged: onChanged,
      ),
      ProjectSection.property => _Columns(
        wide: wide,
        inputs: [PropertyParams(input: _input, onChanged: _set)],
        results: [
          if (_input.address != null)
            NearbySalesCard(input: _input, result: result)
          else
            SectionCard(
              title: 'Ventes autour',
              child: Text(
                'Saisissez l’adresse du bien pour voir les ventes à moins '
                'de 500 m.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          NegotiationCard(
            input: _input,
            result: result,
            fields: NegotiationParams(input: _input, onChanged: _set),
          ),
        ],
      ),
      ProjectSection.budget => _Columns(
        wide: wide,
        inputs: [BudgetParams(input: _input, onChanged: _set)],
        results: [BudgetCard(input: _input, result: result)],
      ),
    };
  }
}

/// Inputs on the left, results on the right; one column when narrow, the
/// [lead] first.
class _Columns extends StatelessWidget {
  const _Columns({
    required this.wide,
    required this.inputs,
    required this.results,
    this.lead,
  });

  final bool wide;
  final List<Widget> inputs;
  final List<Widget> results;

  /// The headline: above the results, or above everything when narrow.
  final Widget? lead;

  static Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: children,
  );

  @override
  Widget build(BuildContext context) {
    if (!wide) return _column([?lead, ...inputs, ...results]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 24,
      children: [
        SizedBox(width: 440, child: _column(inputs)),
        Expanded(child: _column([?lead, ...results])),
      ],
    );
  }
}
