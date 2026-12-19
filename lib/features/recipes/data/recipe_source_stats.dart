import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Where the information of a recipe extracted from a video came from
/// (`RecipeSourceStatsResponse`), as percentages that add up to 100. It says
/// nothing about being right: a video can state a wrong amount.
class RecipeSourceStats {
  const RecipeSourceStats({
    required this.key,
    required this.stated,
    required this.estimated,
    required this.derived,
    required this.missing,
    this.sections = const [],
  });

  /// Null for a missing or empty tree: the backend sends null percentages for
  /// a part with nothing to count, and no tree at all for older jobs.
  static RecipeSourceStats? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    double? percent(String key) => (json[key] as num?)?.toDouble();
    final stated = percent('stated');
    if (stated == null) return null;
    return RecipeSourceStats(
      key: json['key'] as String? ?? '',
      stated: stated,
      estimated: percent('estimated') ?? 0,
      derived: percent('derived') ?? 0,
      missing: percent('missing') ?? 0,
      sections: [for (final child in json['children'] as List? ?? const []) ?fromJson(child)],
    );
  }

  /// `recipe` at the root; `recipeInfo`, `ingredients`, `tools`, `steps` below.
  final String key;

  /// Said, written or shown in the video.
  final double stated;

  /// Guessed by the AI.
  final double estimated;

  /// Worked out by the system from other values.
  final double derived;
  final double missing;
  final List<RecipeSourceStats> sections;
}

/// Keeps the stats on this device: the backend only returns them with the
/// extraction job, not with the recipe, so they would be gone once the recipe
/// is reopened. Another device, or a reinstall, doesn't have them.
///
/// Display-only extra, so no method ever throws.
class RecipeSourceStatsStore {
  static String _key(String recipeId) => 'recipeSourceStats:$recipeId';

  /// [json] is the job's raw `sourceStats`; nothing is kept for an empty one.
  Future<void> save(String recipeId, Object? json) async {
    try {
      if (RecipeSourceStats.fromJson(json) == null) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(recipeId), jsonEncode(json));
    } catch (_) {}
  }

  Future<RecipeSourceStats?> read(String recipeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final text = prefs.getString(_key(recipeId));
      return text == null ? null : RecipeSourceStats.fromJson(jsonDecode(text));
    } catch (_) {
      return null;
    }
  }

  Future<void> remove(String recipeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(recipeId));
    } catch (_) {}
  }
}
