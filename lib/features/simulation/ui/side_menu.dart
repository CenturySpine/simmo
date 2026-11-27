import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/simmo_logo.dart';
import 'project_view.dart';

/// A project in the side menu.
class MenuProject {
  const MenuProject({
    required this.name,
    required this.shown,
    required this.onOpen,
    required this.onSection,
    required this.actions,
    this.number,
    this.withSituation = false,
  });

  final String name;

  /// On its badge; none for the shared simulation, shown with a link.
  final int? number;

  /// Its pages are listed under it.
  final bool shown;

  /// Has its own buyer's situation among its pages (shared simulation).
  final bool withSituation;

  final VoidCallback onOpen;

  /// Opens one of its pages; null is its buyer's situation.
  final ValueChanged<ProjectSection?> onSection;

  /// Its options: label, icon, action.
  final List<(String, IconData, VoidCallback)> actions;
}

/// The app menu: the buyer's situation, then the projects, the shown one
/// with its pages. Reduced to its icons when [collapsed].
class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.buyer,
    required this.situationShown,
    required this.onSituation,
    required this.projects,
    required this.section,
    required this.onAdd,
    this.collapsed = false,
    this.onCollapse,
  });

  /// The buyer in a few words, under "Votre situation".
  final String buyer;
  final bool situationShown;
  final VoidCallback onSituation;
  final List<MenuProject> projects;

  /// The page shown in the shown project; null is its buyer's situation.
  final ProjectSection? section;
  final VoidCallback onAdd;
  final bool collapsed;

  /// Reduces or widens the menu; null in a drawer, which hides instead.
  final VoidCallback? onCollapse;

  @override
  Widget build(BuildContext context) {
    final onCollapse = this.onCollapse;
    final menu = LayoutBuilder(
      // While the width animates, the layout follows the actual width.
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 200;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(collapsed: narrow),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                children: _items(narrow),
              ),
            ),
            if (onCollapse != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: _Item(
                  icon: Icon(
                    collapsed
                        ? Icons.keyboard_double_arrow_right
                        : Icons.keyboard_double_arrow_left,
                  ),
                  label: collapsed ? 'Agrandir le menu' : 'Réduire le menu',
                  collapsed: narrow,
                  onTap: onCollapse,
                ),
              ),
          ],
        );
      },
    );
    if (onCollapse == null) return menu;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: collapsed ? 76 : 280,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: menu,
    );
  }

  List<Widget> _items(bool narrow) => [
    _Item(
      icon: const Icon(Icons.person_outline),
      label: 'Votre situation',
      subtitle: buyer,
      selected: situationShown,
      collapsed: narrow,
      onTap: onSituation,
    ),
    const SizedBox(height: 16),
    if (narrow) const Divider(height: 16) else const _Heading('Projets'),
    for (final project in projects)
      if (project.shown)
        // Outlined with its pages, which tells them apart from the other
        // projects, icons alike.
        Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _projectItem(project, narrow),
              for (final s in [
                if (project.withSituation) null,
                ...ProjectSection.values,
              ])
                _Item(
                  icon: Icon(s?.icon ?? Icons.person_outline),
                  label: s?.label ?? 'Situation',
                  selected: !situationShown && s == section,
                  collapsed: narrow,
                  indent: true,
                  onTap: () => project.onSection(s),
                  trailing: s == ProjectSection.financing
                      ? const _Soon()
                      : null,
                ),
            ],
          ),
        )
      else
        _projectItem(project, narrow),
    _Item(
      icon: const Icon(Icons.add),
      label: 'Nouveau projet',
      collapsed: narrow,
      onTap: onAdd,
    ),
  ];

  Widget _projectItem(MenuProject project, bool narrow) => _Item(
    icon: _Badge(project),
    label: project.name,
    strong: project.shown,
    collapsed: narrow,
    onTap: project.onOpen,
    trailing: _Options(project.actions),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (collapsed) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: SimmoLogo(size: 36)),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
      child: Row(
        spacing: 12,
        children: [
          const SimmoLogo(size: 36),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Simmo',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Simulation de prêt immobilier, avec un petit truc en plus',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

/// A line of the menu; its icon alone, with the label as tooltip, when
/// [collapsed].
class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.collapsed,
    required this.onTap,
    this.subtitle,
    this.selected = false,
    this.strong = false,
    this.indent = false,
    this.trailing,
  });

  final Widget icon;
  final String label;
  final bool collapsed;
  final VoidCallback onTap;
  final String? subtitle;
  final bool selected;

  /// Bold label: the shown project.
  final bool strong;

  /// A page of a project, under it.
  final bool indent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = selected ? AppColors.onPrimaryContainer : AppColors.text;
    final subtitle = this.subtitle;
    final content = IconTheme.merge(
      data: IconThemeData(
        size: 20,
        color: selected
            ? AppColors.onPrimaryContainer
            : AppColors.textSecondary,
      ),
      child: collapsed
          ? Center(child: icon)
          : Row(
              children: [
                if (indent) const SizedBox(width: 28),
                icon,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (strong || selected
                                    ? text.titleSmall
                                    : text.bodyMedium)
                                ?.copyWith(color: color),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
    );
    final tile = Material(
      color: selected ? AppColors.primaryContainer : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: collapsed
                ? EdgeInsets.zero
                : const EdgeInsets.only(left: 12, right: 4),
            child: content,
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: collapsed ? Tooltip(message: label, child: tile) : tile,
    );
  }
}

/// The project number, or a link for the shared simulation; filled when the
/// project is shown.
class _Badge extends StatelessWidget {
  const _Badge(this.project);

  final MenuProject project;

  @override
  Widget build(BuildContext context) {
    final color = project.shown ? AppColors.onPrimary : AppColors.textSecondary;
    final number = project.number;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: project.shown ? AppColors.primary : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: number == null
          ? Icon(Icons.link, size: 16, color: color)
          : Text(
              '$number',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: color),
            ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options(this.actions);

  final List<(String, IconData, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 36,
    child: PopupMenuButton<VoidCallback>(
      tooltip: 'Options du projet',
      icon: const Icon(Icons.more_vert, size: 20),
      padding: EdgeInsets.zero,
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        for (final (label, icon, action) in actions)
          PopupMenuItem(
            value: action,
            child: ListTile(leading: Icon(icon), title: Text(label)),
          ),
      ],
    ),
  );
}

/// The page exists, its content is to come.
class _Soon extends StatelessWidget {
  const _Soon();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Text(
            'Bientôt',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ),
    );
  }
}
