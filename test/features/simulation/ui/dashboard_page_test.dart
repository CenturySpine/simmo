import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmo/app.dart';
import 'package:simmo/core/format.dart';
import 'package:simmo/features/simulation/data/saved_projects.dart';
import 'package:simmo/features/simulation/data/share_link.dart';
import 'package:simmo/features/simulation/domain/project.dart';
import 'package:simmo/features/simulation/domain/simulation_input.dart';
import 'package:simmo/shared/field_rows.dart';

const _address = PropertyAddress(
  label: '69 Rue Louis Becker 69100 Villeurbanne',
  lat: 45.765293,
  lon: 4.871044,
  citycode: '69266',
);

/// Projects kept on the device, the first one shown.
Future<SavedProjects> _saved(List<SimulationInput> inputs) async {
  SharedPreferences.setMockInitialValues({});
  final saved = SavedProjects(await SharedPreferences.getInstance());
  await saved.save([for (final i in inputs) Project(i)], 0);
  return saved;
}

/// The text field on the line of [label].
Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
  matching: find.byType(TextField),
);

/// Opens [label] in the side menu, which comes before the page.
Future<void> _open(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).first);
  await tester.pump();
}

void _largeView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('a first visit opens on the situation, then the simulation', (
    tester,
  ) async {
    _largeView(tester);

    await tester.pumpWidget(const SimmoApp());
    expect(find.text('Commune à tous vos projets'), findsOneWidget);
    expect(find.text('Revenus nets mensuels'), findsOneWidget);

    await tester.tap(find.text('Voir la simulation'));
    await tester.pump();
    expect(find.text('Prix du bien'), findsWidgets);
    expect(find.text('Revenus nets mensuels'), findsNothing);
  });

  testWidgets('typing the loan makes price and payment computed', (
    tester,
  ) async {
    _largeView(tester);

    // The input panel comes first, so `.first` is its label.
    Finder block(String label) => find
        .ancestor(of: find.text(label).first, matching: find.byType(Column))
        .first;
    bool computed(String label) => find
        .descendant(
          of: find
              .ancestor(of: find.text(label).first, matching: find.byType(Row))
              .first,
          matching: find.text('Calculé'),
        )
        .evaluate()
        .isNotEmpty;

    await tester.pumpWidget(const SimmoApp());
    await _open(tester, 'Financement');
    expect(computed('Prix du bien'), isTrue);
    expect(computed('Montant emprunté'), isTrue);
    expect(computed('Mensualité'), isFalse);

    await tester.enterText(
      find.descendant(
        of: block('Montant emprunté'),
        matching: find.byType(TextField),
      ),
      '200000',
    );
    await tester.pump();

    expect(computed('Montant emprunté'), isFalse);
    expect(computed('Prix du bien'), isTrue);
    expect(computed('Mensualité'), isTrue);
  });

  testWidgets('switching to the all-in effort keeps the effort', (
    tester,
  ) async {
    _largeView(tester);

    await tester.pumpWidget(const SimmoApp());
    await _open(tester, 'Financement');
    // 35% of 4,000 €.
    expect(
      find.text(
        'Soit ${euros(1400, cents: true)} par mois, assurance comprise',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Tout compris'));
    await tester.pump();

    expect(find.text(groupDigits('1400')), findsOneWidget);
    expect(find.textContaining('à saisir dans « Budget »'), findsOneWidget);
  });

  testWidgets('charges show in the budget, an offer in the negotiation', (
    tester,
  ) async {
    _largeView(tester);

    await tester.pumpWidget(const SimmoApp());
    await _open(tester, 'Budget');
    expect(find.text('Budget mensuel'), findsOneWidget);
    await tester.enterText(_field('Charges de copropriété (par mois)'), '245');
    await tester.pump();
    expect(find.text(euros(245)), findsOneWidget);

    await _open(tester, 'Le bien');
    expect(find.text('Budget mensuel'), findsNothing);
    await tester.enterText(_field('Votre offre'), '279000');
    await tester.pump();
    expect(find.text(euros(279000)), findsOneWidget);
  });

  testWidgets('a new project keeps the buyer, not the property', (
    tester,
  ) async {
    _largeView(tester);
    final saved = await _saved([
      const SimulationInput(
        netMonthlyIncome: 5100,
        firstTimeBuyer: false,
        rate: 0.031,
        address: _address,
        condoFees: 245,
      ),
    ]);

    await tester.pumpWidget(SimmoApp(saved: saved));
    expect(find.text('69 Rue Louis Becker, Villeurbanne'), findsWidgets);

    await tester.tap(find.text('Nouveau projet'));
    await tester.pump();

    expect(find.text('Projet 2'), findsWidgets);
    // Opened on its property, which names it.
    expect(find.text('Adresse et surface'), findsOneWidget);
    expect(find.textContaining('${euros(5100)} nets par mois'), findsOneWidget);
    expect(saved.active, 1);
    final added = saved.projects[1].input;
    expect(added.netMonthlyIncome, 5100);
    expect(added.firstTimeBuyer, isFalse);
    // The rate of the project shown, its own from now on.
    expect(added.rate, 0.031);
    expect(added.address, isNull);
    expect(added.condoFees, 0);
  });

  testWidgets('the buyer is the same in every project', (tester) async {
    _largeView(tester);
    final saved = await _saved([
      const SimulationInput(address: _address, condoFees: 245, rate: 0.031),
      const SimulationInput(rate: 0.036),
    ]);

    await tester.pumpWidget(SimmoApp(saved: saved));
    // The situation has a page of its own.
    expect(find.text('Revenus nets mensuels'), findsNothing);
    await _open(tester, 'Votre situation');
    expect(find.text('Commune à tous vos projets'), findsOneWidget);
    await tester.enterText(_field('Revenus nets mensuels'), '5200');
    await tester.pump();
    await _open(tester, 'Projet 2');
    await _open(tester, 'Votre situation');

    expect(find.text(groupDigits('5200')), findsOneWidget);
    final [first, second] = saved.projects;
    expect(first.input.netMonthlyIncome, 5200);
    expect(second.input.netMonthlyIncome, 5200);
    // The property and the rate stay their own.
    expect(first.input.condoFees, 245);
    expect(second.input.address, isNull);
    expect(first.input.rate, 0.031);
    expect(second.input.rate, 0.036);
  });

  testWidgets('deleting a project asks first; one always remains', (
    tester,
  ) async {
    _largeView(tester);
    final saved = await _saved([
      const SimulationInput(address: _address),
      const SimulationInput(netMonthlyIncome: 5100),
    ]);
    Future<void> deleteFirst(String answer) async {
      await tester.tap(find.byTooltip('Options du projet').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(find.text('Supprimer ce projet ?'), findsOneWidget);
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(SimmoApp(saved: saved));
    await deleteFirst('Annuler');
    expect(saved.projects, hasLength(2));

    await deleteFirst('Supprimer');
    expect(find.text('69 Rue Louis Becker, Villeurbanne'), findsNothing);
    expect(saved.projects.single.input.netMonthlyIncome, 5100);

    // The last project gives way to a new one, for the same buyer.
    await deleteFirst('Supprimer');
    expect(find.text('Projet 1'), findsWidgets);
    expect(saved.projects.single.input.netMonthlyIncome, 5100);
  });

  testWidgets('a shared simulation is shown apart, never kept', (tester) async {
    _largeView(tester);
    final saved = await _saved([const SimulationInput(netMonthlyIncome: 5100)]);

    await tester.pumpWidget(
      SimmoApp(
        saved: saved,
        sharedFragment: encodeInput(
          const SimulationInput(netMonthlyIncome: 3000),
        ),
      ),
    );
    expect(find.text('Lien partagé'), findsWidgets);
    // Its buyer is not the user's.
    await _open(tester, 'Situation');
    await tester.enterText(_field('Revenus nets mensuels'), '3300');
    await tester.pump();
    expect(saved.projects.single.input.netMonthlyIncome, 5100);

    await _open(tester, 'Votre situation');
    expect(find.text(groupDigits('5100')), findsOneWidget);

    await _open(tester, 'Lien partagé');
    await _open(tester, 'Situation');
    expect(find.text(groupDigits('3300')), findsOneWidget);
    await tester.tap(find.byTooltip('Options du projet').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Lien partagé'), findsNothing);
  });

  testWidgets('fees and loans are lines of the financing', (tester) async {
    _largeView(tester);
    final saved = await _saved([const SimulationInput()]);

    await tester.pumpWidget(SimmoApp(saved: saved));
    // Dossier fees paid by the down payment.
    await tester.tap(
      find.descendant(
        of: find
            .ancestor(
              of: find.text('Frais de dossier').first,
              matching: find.byType(Row),
            )
            .first,
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pump();
    expect(find.text('Frais payés par l’apport'), findsOneWidget);

    await tester.tap(find.text('Ajouter un prêt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prêt épargne logement'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.widgetWithText(AmountRow, 'Montant'),
        matching: find.byType(TextField),
      ),
      '17000',
    );
    await tester.pump();

    final input = saved.projects.single.input;
    expect(input.unfinanced, {Fee.bank});
    expect(input.extraLoans.single.amount, 17000);
    expect(input.extraLoans.single.months, 60);
    // The plan lists it among the loans.
    expect(find.text(euros(17000, cents: true)), findsWidgets);
  });

  testWidgets('plans of a project are compared side by side', (tester) async {
    _largeView(tester);
    final saved = await _saved([const SimulationInput()]);

    await tester.pumpWidget(SimmoApp(saved: saved));
    await tester.tap(find.text('Nouveau plan'));
    await tester.pump();
    // The new plan, shown, has its own dossier fees.
    await tester.enterText(
      find.descendant(
        of: find
            .ancestor(
              of: find.text('Frais de dossier').first,
              matching: find.byType(Row),
            )
            .first,
        matching: find.byType(TextField),
      ),
      '0',
    );
    await tester.pump();

    final [first, second] = saved.projects.single.plans;
    expect(first.input.bankFees, 1000);
    expect(second.input.bankFees, 0);

    await _open(tester, 'Comparaison');
    expect(find.text('Comparaison des plans'), findsOneWidget);
    expect(find.textContaining('« Plan 2 » coûte'), findsOneWidget);
  });

  testWidgets('the menu folds to its icons', (tester) async {
    _largeView(tester);

    await tester.pumpWidget(
      SimmoApp(saved: await _saved([const SimulationInput()])),
    );

    await tester.tap(find.text('Réduire le menu'));
    await tester.pumpAndSettle();
    expect(find.text('Votre situation'), findsNothing);
    await tester.tap(find.byTooltip('Votre situation'));
    await tester.pump();
    expect(find.text('Revenus nets mensuels'), findsOneWidget);

    await tester.tap(find.byTooltip('Agrandir le menu'));
    await tester.pumpAndSettle();
    expect(find.text('Votre situation'), findsWidgets);
  });

  testWidgets('on a phone, the menu is a drawer', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SimmoApp(saved: await _saved([const SimulationInput()])),
    );
    expect(find.text('Nouveau projet'), findsNothing);
    expect(find.text('Financement'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budget'));
    await tester.pumpAndSettle();

    expect(find.text('Nouveau projet'), findsNothing);
    expect(find.text('Budget mensuel'), findsOneWidget);
  });
}
