import 'package:flutter/foundation.dart';

import 'simulation_input.dart';

/// One way to finance a project (a bank's offer, a variant): its simulation
/// and the main parameters the user typed, oldest first, which decide the
/// next ones to compute.
@immutable
class FinancingPlan {
  const FinancingPlan(this.name, this.input, [this.typed = const []]);

  final String name;
  final SimulationInput input;
  final List<MainField> typed;
}

/// One property studied, with its financing plans. The property, its budget
/// and the buyer are the same in every plan; the plan shown is edited.
@immutable
class Project {
  Project(SimulationInput input, [List<MainField> typed = const []])
    : this.plans([FinancingPlan('Plan 1', input, typed)]);

  const Project.plans(this.plans, [this.plan = 0]);

  /// A simulation received as a whole (shared link): every parameter not
  /// computed counts as typed.
  Project.received(SimulationInput input)
    : this(input, [
        for (final f in MainField.values)
          if (!input.computed.contains(f)) f,
      ]);

  final List<FinancingPlan> plans;

  /// Index of the plan shown.
  final int plan;

  FinancingPlan get shown => plans[plan];
  SimulationInput get input => shown.input;
  List<MainField> get typed => shown.typed;

  /// Tab label: the address without its postcode, or `Projet <number>`.
  String name(int number) =>
      input.address?.label.replaceFirst(RegExp(r' \d{5} '), ', ') ??
      'Projet $number';

  /// The shown plan edited; the other plans follow its property, budget and
  /// buyer.
  Project withShown(SimulationInput input, [List<MainField>? typed]) =>
      Project.plans([
        for (final (i, p) in plans.indexed)
          i == plan
              ? FinancingPlan(p.name, input, typed ?? p.typed)
              : FinancingPlan(p.name, p.input.withProjectOf(input), p.typed),
      ], plan);

  /// Every plan with the buyer of [other].
  Project withBuyerOf(SimulationInput other) => Project.plans([
    for (final p in plans)
      FinancingPlan(p.name, p.input.withBuyerOf(other), p.typed),
  ], plan);

  Project showing(int index) => Project.plans(plans, index);

  /// A copy of the shown plan, shown: a new offer starts from the last one.
  Project withNewPlan() {
    var n = plans.length + 1;
    while (plans.any((p) => p.name == 'Plan $n')) {
      n++;
    }
    return Project.plans([
      ...plans,
      FinancingPlan('Plan $n', input, typed),
    ], plans.length);
  }

  Project renamed(String name) => Project.plans([
    for (final (i, p) in plans.indexed)
      i == plan ? FinancingPlan(name, p.input, p.typed) : p,
  ], plan);

  /// Without the plan at [index]; the last plan stays.
  Project withoutPlan(int index) {
    if (plans.length < 2) return this;
    final shown = index < plan || plan == plans.length - 1 ? plan - 1 : plan;
    return Project.plans([...plans]..removeAt(index), shown < 0 ? 0 : shown);
  }
}
