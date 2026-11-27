import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/project.dart';
import '../domain/simulation_input.dart';
import 'share_link.dart';

/// The projects kept on the device (browser local storage) and the one shown
/// last, restored at the next visit. Each plan is kept as its share
/// code (share_link.dart): every value, in a format that stays readable
/// across versions.
class SavedProjects {
  SavedProjects(this._prefs);

  final SharedPreferences _prefs;

  static const _projects = 'projects';
  static const _active = 'activeProject';

  /// The kept projects; none on a first visit. A project kept before the
  /// financing plans is a single plan.
  List<Project> get projects {
    final text = _prefs.getString(_projects);
    if (text == null) return const [];
    FinancingPlan? plan(Object? entry, String name) => switch (entry) {
      {'code': final String code, 'typed': final List<dynamic> typed} =>
        switch (decodeInput(code)) {
          final input? => FinancingPlan(
            entry['name'] as String? ?? name,
            input,
            [for (final i in typed) MainField.values[i as int]],
          ),
          null => null,
        },
      _ => null,
    };
    try {
      return [
        for (final entry in jsonDecode(text) as List)
          if (entry case {'plans': final List<dynamic> plans})
            Project.plans([
              for (final p in plans) ?plan(p, 'Plan 1'),
            ], entry['plan'] as int? ?? 0)
          else if (plan(entry, 'Plan 1') case final single?)
            Project.plans([single]),
      ].where((p) => p.plans.isNotEmpty && p.plan < p.plans.length).toList();
    } on Object {
      return const [];
    }
  }

  /// Index of the project shown last.
  int get active => _prefs.getInt(_active) ?? 0;

  Future<void> save(List<Project> projects, int active) => Future.wait([
    _prefs.setString(
      _projects,
      jsonEncode([
        for (final p in projects)
          {
            'plans': [
              for (final plan in p.plans)
                {
                  'name': plan.name,
                  'code': encodeInput(plan.input),
                  'typed': [for (final f in plan.typed) f.index],
                },
            ],
            'plan': p.plan,
          },
      ]),
    ),
    _prefs.setInt(_active, active),
  ]);

  /// Forgets every project.
  Future<void> clear() =>
      Future.wait([_prefs.remove(_projects), _prefs.remove(_active)]);
}
