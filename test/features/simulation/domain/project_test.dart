import 'package:flutter_test/flutter_test.dart';
import 'package:simmo/features/simulation/domain/project.dart';
import 'package:simmo/features/simulation/domain/simulation_input.dart';

void main() {
  plans();

  test('a project is named after its address', () {
    const address = PropertyAddress(
      label: '69 Rue Louis Becker 69100 Villeurbanne',
      lat: 45.765293,
      lon: 4.871044,
      citycode: '69266',
    );
    expect(Project(const SimulationInput()).name(2), 'Projet 2');
    expect(
      Project(const SimulationInput(address: address)).name(2),
      '69 Rue Louis Becker, Villeurbanne',
    );
  });

  test('a shared simulation counts its inputs as typed', () {
    final project = Project.received(
      const SimulationInput(computed: {MainField.price, MainField.payment}),
    );
    expect(project.typed, [
      MainField.downPayment,
      MainField.loan,
      MainField.duration,
    ]);
  });
}

void plans() {
  group('financing plans', () {
    final project = Project(const SimulationInput(rate: 0.038, condoFees: 100))
        .withNewPlan();

    test('a new plan copies the shown one, and is shown', () {
      expect(project.plans.map((p) => p.name), ['Plan 1', 'Plan 2']);
      expect(project.plan, 1);
      expect(project.input.rate, 0.038);
    });

    test('the financing is the plan\'s own, the property the project\'s', () {
      final edited = project.withShown(
        project.input.copyWith(
          rate: 0.0367,
          bankFees: 685,
          condoFees: 245,
          netMonthlyIncome: 5100,
        ),
      );
      final [first, second] = edited.plans;
      expect(second.input.rate, 0.0367);
      expect(first.input.rate, 0.038);
      expect(first.input.bankFees, const SimulationInput().bankFees);
      expect(first.input.condoFees, 245);
      expect(first.input.netMonthlyIncome, 5100);
    });

    test('renamed, deleted; the last plan stays', () {
      final named = project.renamed('CA');
      expect(named.shown.name, 'CA');
      final left = named.withoutPlan(1);
      expect(left.plans.single.name, 'Plan 1');
      expect(left.plan, 0);
      expect(left.withoutPlan(0).plans, hasLength(1));
    });
  });
}
