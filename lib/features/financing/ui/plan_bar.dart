import 'package:flutter/material.dart';

import '../../../shared/section_card.dart';
import '../../simulation/domain/project.dart';
import 'label_field.dart';

/// The financing plans of a project: pick, add, rename, delete.
class PlanBar extends StatelessWidget {
  const PlanBar({super.key, required this.project, required this.onChanged});

  final Project project;
  final ValueChanged<Project> onChanged;

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce plan ?'),
        content: Text('« ${planLabel(project.shown)} » sera perdu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) onChanged(project.withoutPlan(project.plan));
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Plans de financement',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, plan) in project.plans.indexed)
                ChoiceChip(
                  label: Text(planLabel(plan)),
                  selected: i == project.plan,
                  onSelected: (_) => onChanged(project.showing(i)),
                ),
              TextButton.icon(
                onPressed: () => onChanged(project.withNewPlan()),
                icon: const Icon(Icons.add),
                label: const Text('Nouveau plan'),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: LabelField(
                  text: project.shown.name,
                  hint: 'Nom du plan (la banque, par exemple)',
                  onChanged: (name) => onChanged(project.renamed(name)),
                ),
              ),
              if (project.plans.length > 1)
                IconButton(
                  tooltip: 'Supprimer ce plan',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => _delete(context),
                ),
            ],
          ),
          Text(
            'Un nouveau plan reprend celui affiché : saisissez-y l’offre '
            'd’une autre banque. Le bien, le budget et votre situation sont '
            'communs à tous les plans.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

String planLabel(FinancingPlan plan) =>
    plan.name.trim().isEmpty ? 'Sans nom' : plan.name.trim();
