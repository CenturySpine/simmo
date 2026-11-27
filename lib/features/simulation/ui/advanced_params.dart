import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../shared/field_rows.dart';
import '../../../shared/number_field.dart';
import '../../../shared/section_card.dart';
import '../domain/simulation_input.dart';
import '../domain/simulation_result.dart';
import 'address_field.dart';
import 'commune_field.dart';

/// The buyer in a few words: income and household.
String buyerSummary(SimulationInput input) {
  final children = input.children;
  return [
    '${euros(input.netMonthlyIncome)} nets par mois',
    if (input.couple) 'en couple',
    if (children > 0) '$children enfant${children > 1 ? 's' : ''}',
  ].join(', ');
}

/// The buyer's situation, the same in every project: income, household and
/// current housing.
class BuyerParams extends StatelessWidget {
  const BuyerParams({
    super.key,
    required this.input,
    required this.result,
    required this.onChanged,
    required this.wide,
  });

  final SimulationInput input;
  final SimulationResult result;
  final ValueChanged<SimulationInput> onChanged;

  /// Income and household side by side.
  final bool wide;

  void _set(SimulationInput Function(SimulationInput) change) =>
      onChanged(change(input));

  @override
  Widget build(BuildContext context) {
    final income = [
      FieldRow(
        'Revenus nets mensuels',
        NumberField(
          value: input.netMonthlyIncome,
          decimals: 2,
          dense: true,
          onChanged: (v) => _set((i) => i.copyWith(netMonthlyIncome: v)),
        ),
      ),
      AmountRow(
        'Revenu fiscal de référence N-2',
        input.referenceTaxIncome,
        (v) => _set((i) => i.copyWith(referenceTaxIncome: v)),
      ),
      AutoRow(
        'Taux de prélèvement à la source',
        typed: input.withholdingRate,
        computed: result.withholdingRate,
        scale: 100,
        decimals: 1,
        suffix: '%',
        onChanged: (v) => _set((i) => i.copyWith(withholdingRate: () => v)),
      ),
      AmountRow(
        'Revenus locatifs (retenus à 70 %)',
        input.rentalIncome,
        (v) => _set((i) => i.copyWith(rentalIncome: v)),
      ),
      AmountRow(
        'Autres crédits (par mois)',
        input.otherLoans,
        (v) => _set((i) => i.copyWith(otherLoans: v)),
      ),
    ];
    final household = [
      ToggleRow(
        'En couple',
        input.couple,
        (v) => _set((i) => i.copyWith(couple: v)),
      ),
      FieldRow(
        'Enfants à charge',
        NumberField(
          value: input.children.toDouble(),
          suffix: '',
          dense: true,
          onChanged: (v) => _set((i) => i.copyWith(children: v.round())),
        ),
      ),
      FieldRow(
        'Âge de l’emprunteur',
        NumberField(
          value: input.borrowerAge.toDouble(),
          suffix: 'ans',
          dense: true,
          onChanged: (v) => _set((i) => i.copyWith(borrowerAge: v.round())),
        ),
      ),
      ToggleRow(
        'Primo-accédant',
        input.firstTimeBuyer,
        (v) => _set((i) => i.copyWith(firstTimeBuyer: v)),
      ),
    ];
    final housing = [
      AmountRow(
        'Loyer (par mois)',
        input.currentRent,
        (v) => _set((i) => i.copyWith(currentRent: v)),
      ),
      AmountRow(
        'Charges, énergie et assurance (par mois)',
        input.currentUtilities,
        (v) => _set((i) => i.copyWith(currentUtilities: v)),
      ),
    ];
    final incomeCard = _card('Revenus', income);
    final rest = [_card('Foyer', household), _card('Logement actuel', housing)];
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              Expanded(child: incomeCard),
              Expanded(child: Column(spacing: 16, children: rest)),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [incomeCard, ...rest],
          );
  }
}

Widget _card(String title, List<Widget> fields) => SectionCard(
  title: title,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: fields,
  ),
);

/// The property: where it is, which gives the zone and the nearby sales, its
/// surface, kind and the costs that come with it.
class PropertyParams extends StatelessWidget {
  const PropertyParams({
    super.key,
    required this.input,
    required this.onChanged,
  });

  final SimulationInput input;
  final ValueChanged<SimulationInput> onChanged;

  void _set(SimulationInput Function(SimulationInput) change) =>
      onChanged(change(input));

  @override
  Widget build(BuildContext context) {
    final existing = input.propertyKind == PropertyKind.existing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _card('Adresse et surface', [
          AddressField(
            address: input.address,
            onChanged: (address, zone) =>
                _set((i) => i.copyWith(address: () => address, zone: zone)),
          ),
          FieldRow(
            'Surface habitable',
            NumberField(
              value: input.surface,
              decimals: 2,
              suffix: 'm²',
              dense: true,
              onChanged: (v) => _set((i) => i.copyWith(surface: v)),
            ),
          ),
        ]),
        _card('Caractéristiques', [
          ChoiceRow<PropertyKind>(
            'Type',
            const {
              PropertyKind.existing: 'Ancien',
              PropertyKind.newBuild: 'Neuf',
            },
            input.propertyKind,
            (v) => _set((i) => i.copyWith(propertyKind: v)),
          ),
          ChoiceRow<DwellingType>(
            'Logement',
            const {
              DwellingType.apartment: 'Appartement',
              DwellingType.house: 'Maison',
            },
            input.dwellingType,
            (v) => _set((i) => i.copyWith(dwellingType: v)),
          ),
          CommuneField(
            zone: input.zone,
            onZone: (v) => _set((i) => i.copyWith(zone: v)),
          ),
          ChoiceRow<PtzZone>(
            'Zone',
            const {
              PtzZone.a: 'A',
              PtzZone.b1: 'B1',
              PtzZone.b2: 'B2',
              PtzZone.c: 'C',
            },
            input.zone,
            (v) => _set((i) => i.copyWith(zone: v)),
          ),
          if (existing && !input.firstTimeBuyer)
            ToggleRow(
              'Droits de mutation à 5 %',
              input.raisedTransferTax,
              (v) => _set((i) => i.copyWith(raisedTransferTax: v)),
            ),
          ToggleRow(
            'DPE A ou B (garantie moins chère)',
            input.efficientHome,
            (v) => _set((i) => i.copyWith(efficientHome: v)),
          ),
          AmountRow(
            'Travaux',
            input.works,
            (v) => _set((i) => i.copyWith(works: v)),
          ),
          AmountRow(
            'Frais d’agence (acquéreur)',
            input.agencyFees,
            (v) => _set((i) => i.copyWith(agencyFees: v)),
          ),
          AmountRow(
            'Dont mobilier',
            input.furniture,
            (v) => _set((i) => i.copyWith(furniture: v)),
          ),
        ]),
      ],
    );
  }
}

/// The asking, offer and maximum prices; the negotiation card shows their
/// effect below.
class NegotiationParams extends StatelessWidget {
  const NegotiationParams({
    super.key,
    required this.input,
    required this.onChanged,
  });

  final SimulationInput input;
  final ValueChanged<SimulationInput> onChanged;

  void _set(SimulationInput Function(SimulationInput) change) =>
      onChanged(change(input));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AmountRow(
          'Prix affiché',
          input.askingPrice,
          (v) => _set((i) => i.copyWith(askingPrice: v)),
        ),
        AmountRow(
          'Votre offre',
          input.offerPrice,
          (v) => _set((i) => i.copyWith(offerPrice: v)),
        ),
        AmountRow(
          'Votre plafond',
          input.maxPrice,
          (v) => _set((i) => i.copyWith(maxPrice: v)),
        ),
      ],
    );
  }
}

/// What the property costs day to day, and the condominium works; all
/// optional.
class BudgetParams extends StatelessWidget {
  const BudgetParams({super.key, required this.input, required this.onChanged});

  final SimulationInput input;
  final ValueChanged<SimulationInput> onChanged;

  void _set(SimulationInput Function(SimulationInput) change) =>
      onChanged(change(input));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _card('Après l’achat', [
          AmountRow(
            'Charges de copropriété (par mois)',
            input.condoFees,
            (v) => _set((i) => i.copyWith(condoFees: v)),
          ),
          AmountRow(
            'Taxe foncière (par an)',
            input.propertyTax,
            (v) => _set((i) => i.copyWith(propertyTax: v)),
          ),
          AmountRow(
            'Énergie et assurance habitation (par mois)',
            input.utilities,
            (v) => _set((i) => i.copyWith(utilities: v)),
          ),
        ]),
        _card('Travaux de copropriété', [
          AmountRow(
            'Appels de fonds à payer à l’achat',
            input.condoCalls,
            (v) => _set((i) => i.copyWith(condoCalls: v)),
          ),
          AmountRow(
            'Votre part des travaux à venir',
            input.condoWorks,
            (v) => _set((i) => i.copyWith(condoWorks: v)),
          ),
          FieldRow(
            'Dans combien d’années',
            NumberField(
              value: input.condoWorksYears.toDouble(),
              suffix: 'ans',
              dense: true,
              onChanged: (v) =>
                  _set((i) => i.copyWith(condoWorksYears: v.round())),
            ),
          ),
        ]),
      ],
    );
  }
}
