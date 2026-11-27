import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/section_card.dart';

/// The financing of a project: its financing plans and the bank offers
/// compared. Not built yet: a page that says what is coming.
class FinancingPage extends StatelessWidget {
  const FinancingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.account_balance_outlined,
            size: 32,
            color: AppColors.primary,
          ),
          const SizedBox(height: 12),
          Text('Bientôt disponible', style: text.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Vous construirez ici les plans de financement de ce projet et '
            'comparerez les offres des banques.',
            style: text.bodyMedium,
          ),
        ],
      ),
    );
  }
}
