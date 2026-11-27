import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/native_share.dart';
import '../../legal/ui/site_footer.dart';
import '../data/saved_projects.dart';
import '../data/share_link.dart';
import '../domain/project.dart';
import '../domain/simulation_input.dart';
import '../domain/simulator.dart';
import 'advanced_params.dart';
import 'project_view.dart';
import 'side_menu.dart';

/// The whole app: a side menu (a drawer on a phone) with the buyer's
/// situation and the projects, and the page picked there.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.saved, this.sharedFragment = ''});

  /// Projects kept on the device; null in tests.
  final SavedProjects? saved;

  /// Fragment of the opening URL: a shared simulation, if any.
  final String sharedFragment;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  /// Never empty: a new buyer starts with one project.
  late List<Project> _projects;
  var _active = 0;

  /// One per project: its pages start afresh when another project takes
  /// its place.
  late List<Key> _keys;

  /// No project kept yet: the buyer's situation is to fill in first.
  late final bool _firstVisit;

  /// The simulation of the opening link: a project of its own, never kept.
  Project? _shared;
  var _showShared = false;

  /// The page shown: a page of the shown project, or its buyer's situation
  /// (null).
  ProjectSection? _section;

  /// Side menu reduced to its icons.
  var _collapsed = false;

  final _scaffold = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    final saved = widget.saved;
    _projects = saved?.projects ?? const [];
    _firstVisit = _projects.isEmpty;
    if (_firstVisit) _projects = const [Project(SimulationInput())];
    _active = (saved?.active ?? 0).clamp(0, _projects.length - 1);
    _keys = [for (final _ in _projects) UniqueKey()];
    _section = _firstVisit ? null : ProjectSection.simulation;
    final shared = decodeInput(widget.sharedFragment);
    if (shared != null) {
      _shared = Project.received(shared);
      _showShared = true;
      _section = ProjectSection.simulation;
    }
  }

  Project get _shown => _showShared ? _shared! : _projects[_active];

  void _save() => widget.saved?.save(_projects, _active);

  void _update(Project project) {
    if (_showShared) {
      setState(() => _shared = project);
      return;
    }
    setState(() {
      // The buyer is the same in every project.
      _projects = [
        for (final (i, p) in _projects.indexed)
          i == _active
              ? project
              : Project(p.input.withBuyerOf(project.input), p.typed),
      ];
    });
    _save();
  }

  /// Shows another page; on a phone, the menu gives way to it.
  void _go(VoidCallback change) {
    setState(change);
    _scaffold.currentState?.closeDrawer();
  }

  void _openSituation() => _go(() {
    _showShared = false;
    _section = null;
  });

  /// Shows project [index] on [section], else on the page shown.
  void _openProject(int index, [ProjectSection? section]) {
    _go(() {
      _showShared = false;
      _active = index;
      _section = section ?? _section ?? ProjectSection.simulation;
    });
    _save();
  }

  void _closeShared() => _go(() {
    _shared = null;
    _showShared = false;
  });

  /// A project for another property: same buyer, and the rate of the project
  /// shown.
  Project get _newProject => Project(
    const SimulationInput()
        .withBuyerOf(_projects.first.input)
        .copyWith(rate: _projects[_active].input.rate),
  );

  /// Adds a project and opens it on its property, which names it.
  void _add() {
    _go(() {
      _projects = [..._projects, _newProject];
      _keys.add(UniqueKey());
      _active = _projects.length - 1;
      _showShared = false;
      _section = ProjectSection.property;
    });
    _save();
  }

  Future<void> _delete(int index) async {
    final name = _projects[index].name(index + 1);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce projet ?'),
        content: Text('« $name » sera effacé de cet appareil.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      final replacement = _newProject;
      _projects = [..._projects]..removeAt(index);
      _keys.removeAt(index);
      // The last project gives way to a new one.
      if (_projects.isEmpty) {
        _projects = [replacement];
        _keys.add(UniqueKey());
      }
      if (index < _active) _active--;
      _active = min(_active, _projects.length - 1);
    });
    _save();
  }

  /// Forgets every project kept on this device (RGPD) and starts afresh.
  void _clearData() {
    widget.saved?.clear();
    setState(() {
      _projects = const [Project(SimulationInput())];
      _keys = [UniqueKey()];
      _active = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Données de cet appareil effacées')),
    );
  }

  /// Shares a link reproducing [project]: the share sheet on a phone,
  /// otherwise a copy; the link is shown when the browser refuses the
  /// clipboard.
  Future<void> _share(Project project) async {
    final link = shareLink(project.input);
    if (await shareNatively(title: 'Simulation Simmo', url: link)) return;
    try {
      await Clipboard.setData(ClipboardData(text: link));
    } on PlatformException {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Lien de la simulation'),
          content: SelectableText(link),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lien de la simulation copié')),
    );
  }

  String get _title =>
      _section?.label ?? (_showShared ? 'Situation' : 'Votre situation');

  String get _subtitle => _section == null && !_showShared
      ? 'Commune à tous vos projets'
      : _showShared
      ? 'Lien partagé'
      : _projects[_active].name(_active + 1);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Room for the menu beside the page.
        final docked = constraints.maxWidth >= 840;
        final menu = _menu(docked);
        final onShare = _section == null ? null : () => _share(_shown);
        return Scaffold(
          key: _scaffold,
          appBar: docked
              ? null
              : AppBar(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_title),
                      Text(
                        _subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  actions: [
                    if (onShare != null)
                      IconButton(
                        tooltip: 'Partager',
                        icon: const Icon(Icons.link),
                        onPressed: onShare,
                      ),
                  ],
                ),
          drawer: docked ? null : Drawer(child: SafeArea(child: menu)),
          body: SafeArea(
            child: docked
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      menu,
                      Expanded(child: _page(docked, onShare)),
                    ],
                  )
                : _page(docked, onShare),
          ),
        );
      },
    );
  }

  Widget _menu(bool docked) {
    final shared = _shared;
    return SideMenu(
      buyer: buyerSummary(_projects[_active].input),
      situationShown: !_showShared && _section == null,
      onSituation: _openSituation,
      section: _section,
      projects: [
        if (shared != null)
          MenuProject(
            name: 'Lien partagé',
            shown: _showShared,
            withSituation: true,
            onOpen: () => _go(() {
              _showShared = true;
              _section ??= ProjectSection.simulation;
            }),
            onSection: (section) => _go(() {
              _showShared = true;
              _section = section;
            }),
            actions: [
              ('Partager', Icons.link, () => _share(shared)),
              ('Fermer', Icons.close, _closeShared),
            ],
          ),
        for (final (i, project) in _projects.indexed)
          MenuProject(
            name: project.name(i + 1),
            number: i + 1,
            shown: !_showShared && i == _active,
            onOpen: () => _openProject(i),
            onSection: (section) => _openProject(i, section),
            actions: [
              ('Partager', Icons.link, () => _share(project)),
              ('Supprimer', Icons.delete_outline, () => _delete(i)),
            ],
          ),
      ],
      onAdd: _add,
      collapsed: docked && _collapsed,
      onCollapse: docked
          ? () => setState(() => _collapsed = !_collapsed)
          : null,
    );
  }

  /// The page shown, then the footer; its title above when [docked] (in the
  /// app bar otherwise).
  Widget _page(bool docked, VoidCallback? onShare) => LayoutBuilder(
    builder: (context, constraints) {
      final padding = docked ? 32.0 : 16.0;
      final wide = constraints.maxWidth - 2 * padding >= 880;
      final section = _section;
      final shown = _shown;
      return SingleChildScrollView(
        // Each page opens at its top.
        key: ValueKey((_showShared ? null : _keys[_active], section)),
        padding: EdgeInsets.all(padding),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (docked) ...[
                  _PageHeader(
                    title: _title,
                    subtitle: _subtitle,
                    onShare: onShare,
                  ),
                  const SizedBox(height: 24),
                ],
                if (section != null)
                  ProjectView(
                    project: shown,
                    section: section,
                    onChanged: _update,
                    wide: wide,
                  )
                else ...[
                  BuyerParams(
                    input: shown.input,
                    result: simulate(shown.input),
                    onChanged: (input) => _update(Project(input, shown.typed)),
                    wide: wide,
                  ),
                  if (_firstVisit && !_showShared)
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: () =>
                              _openProject(_active, ProjectSection.simulation),
                          icon: const Icon(Icons.arrow_forward),
                          iconAlignment: IconAlignment.end,
                          label: const Text('Voir la simulation'),
                        ),
                      ),
                    ),
                ],
                SiteFooter(onClearData: _clearData),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.title,
    required this.subtitle,
    required this.onShare,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final onShare = this.onShare;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(title, style: text.headlineSmall),
              Text(
                subtitle,
                style: text.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (onShare != null)
          TextButton.icon(
            onPressed: onShare,
            icon: const Icon(Icons.link, size: 20),
            label: const Text('Partager'),
          ),
      ],
    );
  }
}
