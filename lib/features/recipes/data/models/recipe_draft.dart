/// Editable, mutable copy of a recipe for the personal-recipe editor, built
/// from `GET /api/v1/recipes/{id}` and serialized back to `PUT` of the same
/// path (`RecipeRequest`).
///
/// That PUT is a full replace with strict BE rules, all mirrored by
/// [RecipeDraft.validate] so the customer sees them before saving:
/// - a row may lack a catalog id (`ingredientId`/`toolId = null`, kept by its
///   `rawName`) only in a PERSONAL recipe — every row carries a client `ref`
///   (its [DraftIngredient.key]/[DraftTool.key]) and step items point at rows
///   by that `ref`, so several unmatched rows stay distinguishable;
/// - no catalog id may appear twice;
/// - with any steps, each ingredient's step usage must add up to exactly
///   its recipe quantity, and a step's tool quantity can't exceed the
///   recipe's;
/// - `prepTimeMinutes`/`cookTimeMinutes` must equal the summed durations of
///   PREPARATION/COOKING steps — so the draft derives them from steps.
/// Media (video, images, step images) is passed through untouched; leaving
/// it out would delete it.
library;

import '../../domain/entities/recipe.dart';

enum DraftStepType {
  preparation('PREPARATION', 'Chuẩn bị'),
  cooking('COOKING', 'Nấu/Nướng');

  const DraftStepType(this.api, this.label);

  final String api;
  final String label;

  static DraftStepType fromApi(String? value) =>
      DraftStepType.values.firstWhere((t) => t.api == value, orElse: () => DraftStepType.preparation);
}

/// Formats a quantity without a pointless trailing `.0`.
String formatQuantity(num value) {
  final d = value.toDouble();
  if (d == d.roundToDouble()) return d.toStringAsFixed(0);
  return d.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

double _qty(Object? v) => (v as num?)?.toDouble() ?? 0;

/// Compares quantities as the BE does (`BigDecimal.compareTo`), tolerating
/// floating-point noise from client-side sums.
bool _sameQty(double a, double b) => (a - b).abs() < 1e-6;

int _localKeySeq = 0;
String _newLocalKey() => 'new-${++_localKeySeq}';

class DraftIngredient {
  DraftIngredient({
    required this.key,
    required this.ingredientId,
    required this.name,
    required this.quantity,
    required this.unit,
    this.note,
  });

  /// Stable editor key: the recipe-ingredient ROW id for existing rows (what
  /// step items point at), a local id for rows added in the editor.
  final String key;
  String? ingredientId;
  String name;
  double quantity;
  String unit;
  String? note;

  bool get inCatalog => ingredientId != null;

  factory DraftIngredient.create({required String ingredientId, required String name}) =>
      DraftIngredient(key: _newLocalKey(), ingredientId: ingredientId, name: name, quantity: 0, unit: '');
}

class DraftTool {
  DraftTool({required this.key, required this.toolId, required this.name, required this.quantity, this.note});

  final String key;
  String? toolId;
  String name;
  double quantity;
  String? note;

  bool get inCatalog => toolId != null;

  factory DraftTool.create({required String toolId, required String name}) =>
      DraftTool(key: _newLocalKey(), toolId: toolId, name: name, quantity: 1);
}

/// One ingredient/tool used by a step, pointing at a recipe-level row by
/// [DraftIngredient.key]/[DraftTool.key] (never by catalog id, so mapping an
/// unmatched row to the catalog fixes its step usages too).
class DraftStepItem {
  DraftStepItem({required this.refKey, required this.quantity, this.note});

  final String refKey;
  double quantity;
  String? note;
}

class DraftStep {
  DraftStep({
    required this.instruction,
    required this.durationMinutes,
    required this.type,
    this.notes,
    List<String>? imageIds,
    List<DraftStepItem>? ingredients,
    List<DraftStepItem>? tools,
  }) : imageIds = imageIds ?? [],
       ingredients = ingredients ?? [],
       tools = tools ?? [];

  String instruction;
  int durationMinutes;
  DraftStepType type;
  String? notes;
  final List<String> imageIds;
  final List<DraftStepItem> ingredients;
  final List<DraftStepItem> tools;

  DraftStep copy() => DraftStep(
    instruction: instruction,
    durationMinutes: durationMinutes,
    type: type,
    notes: notes,
    imageIds: [...imageIds],
    ingredients: [for (final i in ingredients) DraftStepItem(refKey: i.refKey, quantity: i.quantity, note: i.note)],
    tools: [for (final t in tools) DraftStepItem(refKey: t.refKey, quantity: t.quantity, note: t.note)],
  );
}

class RecipeDraft {
  RecipeDraft({
    required this.id,
    required this.recipeStatus,
    required this.title,
    required this.description,
    required this.categoryId,
    required this.difficulty,
    required this.servings,
    required this.manualPrepMinutes,
    required this.manualCookMinutes,
    required this.videoId,
    required this.imageIds,
    required this.ingredients,
    required this.tools,
    required this.steps,
  });

  final String id;

  /// Sent back unchanged — this editor never publishes a recipe.
  final String recipeStatus;

  /// Unmatched (no catalog id) rows are only savable in PERSONAL recipes.
  bool get isPersonal => recipeStatus == 'PERSONAL';
  String title;
  String description;
  String? categoryId;
  RecipeDifficulty difficulty;
  int servings;

  /// Only used when there are no steps; otherwise times come from steps.
  int manualPrepMinutes;
  int manualCookMinutes;
  final String? videoId;
  final List<String> imageIds;
  final List<DraftIngredient> ingredients;
  final List<DraftTool> tools;
  final List<DraftStep> steps;

  int _stepMinutes(DraftStepType type) =>
      steps.where((s) => s.type == type).fold(0, (sum, s) => sum + s.durationMinutes);

  int get prepMinutes => steps.isEmpty ? manualPrepMinutes : _stepMinutes(DraftStepType.preparation);
  int get cookMinutes => steps.isEmpty ? manualCookMinutes : _stepMinutes(DraftStepType.cooking);

  DraftIngredient? ingredientByKey(String key) {
    for (final i in ingredients) {
      if (i.key == key) return i;
    }
    return null;
  }

  DraftTool? toolByKey(String key) {
    for (final t in tools) {
      if (t.key == key) return t;
    }
    return null;
  }

  /// Sum of this ingredient's usage across all steps.
  double stepUsage(DraftIngredient ingredient) => steps.fold(
    0.0,
    (sum, s) => sum + s.ingredients.where((i) => i.refKey == ingredient.key).fold(0.0, (a, i) => a + i.quantity),
  );

  bool isUsedInSteps(String refKey) =>
      steps.any((s) => s.ingredients.any((i) => i.refKey == refKey) || s.tools.any((t) => t.refKey == refKey));

  /// Ingredients whose recipe quantity disagrees with their step usage.
  List<DraftIngredient> get ingredientsOutOfSync {
    if (steps.isEmpty) return const [];
    return [
      for (final i in ingredients)
        if (!_sameQty(stepUsage(i), i.quantity)) i,
    ];
  }

  /// One-tap fix: set each used ingredient's recipe quantity to what its
  /// steps add up to (unused ones are left for the customer to decide).
  void syncIngredientTotalsFromSteps() {
    for (final i in ingredients) {
      final used = stepUsage(i);
      if (used > 0) i.quantity = used;
    }
  }

  void removeIngredient(DraftIngredient ingredient) {
    ingredients.remove(ingredient);
    for (final s in steps) {
      s.ingredients.removeWhere((i) => i.refKey == ingredient.key);
    }
  }

  void removeTool(DraftTool tool) {
    tools.remove(tool);
    for (final s in steps) {
      s.tools.removeWhere((t) => t.refKey == tool.key);
    }
  }

  /// Every reason the BE would reject this draft, in Vietnamese, grouped by
  /// editor section so the screen can badge the right tab. Empty = savable.
  Map<RecipeDraftSection, List<String>> validate() {
    final errors = <RecipeDraftSection, List<String>>{};
    void add(RecipeDraftSection section, String message) => errors.putIfAbsent(section, () => []).add(message);

    if (title.trim().isEmpty) add(RecipeDraftSection.info, 'Tên công thức không được để trống.');
    if (servings < 1) add(RecipeDraftSection.info, 'Số phần ăn phải từ 1 trở lên.');

    final seenIngredients = <String>{};
    for (final i in ingredients) {
      if (!i.inCatalog) {
        if (!isPersonal) {
          add(RecipeDraftSection.ingredients, '"${i.name}" chưa có trong danh mục: chọn nguyên liệu tương ứng hoặc xoá.');
        } else if (i.name.trim().isEmpty) {
          add(RecipeDraftSection.ingredients, 'Có nguyên liệu chưa có tên.');
        }
      } else if (!seenIngredients.add(i.ingredientId!)) {
        add(RecipeDraftSection.ingredients, '"${i.name}" bị trùng.');
      }
      if (i.quantity <= 0) add(RecipeDraftSection.ingredients, '"${i.name}" cần lượng lớn hơn 0.');
      if (i.unit.trim().isEmpty) add(RecipeDraftSection.ingredients, '"${i.name}" cần đơn vị (g, ml, quả…).');
    }

    final seenTools = <String>{};
    for (final t in tools) {
      if (!t.inCatalog) {
        if (!isPersonal) {
          add(RecipeDraftSection.tools, '"${t.name}" chưa có trong danh mục: chọn dụng cụ tương ứng hoặc xoá.');
        } else if (t.name.trim().isEmpty) {
          add(RecipeDraftSection.tools, 'Có dụng cụ chưa có tên.');
        }
      } else if (!seenTools.add(t.toolId!)) {
        add(RecipeDraftSection.tools, '"${t.name}" bị trùng.');
      }
      if (t.quantity <= 0) add(RecipeDraftSection.tools, '"${t.name}" cần số lượng lớn hơn 0.');
    }

    for (var n = 0; n < steps.length; n++) {
      final s = steps[n];
      if (s.instruction.trim().isEmpty) add(RecipeDraftSection.steps, 'Bước ${n + 1} chưa có nội dung.');
      for (final item in s.tools) {
        final tool = toolByKey(item.refKey);
        if (tool != null && item.quantity > tool.quantity + 1e-6) {
          add(
            RecipeDraftSection.steps,
            'Bước ${n + 1} dùng ${formatQuantity(item.quantity)} "${tool.name}", nhiều hơn số lượng trong công thức (${formatQuantity(tool.quantity)}).',
          );
        }
      }
    }

    if (steps.isNotEmpty) {
      for (final i in ingredients) {
        final used = stepUsage(i);
        if (_sameQty(used, i.quantity)) continue;
        add(
          RecipeDraftSection.ingredients,
          used == 0
              ? '"${i.name}" chưa được dùng ở bước nào: thêm vào một bước hoặc xoá.'
              : '"${i.name}": tổng ở các bước (${formatQuantity(used)} ${i.unit}) phải bằng lượng trong công thức (${formatQuantity(i.quantity)} ${i.unit}).',
        );
      }
    }
    return errors;
  }

  factory RecipeDraft.fromJson(Map<String, dynamic> json) {
    final ingredients = [
      for (final e in (json['ingredients'] as List? ?? const []).cast<Map<String, dynamic>>())
        DraftIngredient(
          key: e['id'] as String,
          ingredientId: e['ingredientId'] as String?,
          name: _displayName(e, 'ingredientName'),
          quantity: _qty(e['quantity']),
          unit: e['unit'] as String? ?? '',
          note: e['note'] as String?,
        ),
    ];
    final tools = [
      for (final e in (json['tools'] as List? ?? const []).cast<Map<String, dynamic>>())
        DraftTool(
          key: e['id'] as String,
          toolId: e['toolId'] as String?,
          name: _displayName(e, 'toolName'),
          quantity: _qty(e['quantity']),
          note: e['note'] as String?,
        ),
    ];
    final rawSteps = (json['steps'] as List? ?? const []).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => ((a['stepNumber'] as num?) ?? 0).compareTo((b['stepNumber'] as num?) ?? 0));
    final steps = [
      for (final s in rawSteps)
        DraftStep(
          instruction: s['instruction'] as String? ?? '',
          durationMinutes: (s['durationMinutes'] as num?)?.toInt() ?? 0,
          type: DraftStepType.fromApi(s['recipeStepType'] as String?),
          notes: s['notes'] as String?,
          imageIds: (s['imageIds'] as List? ?? const []).cast<String>().toList(),
          ingredients: [
            for (final i in (s['ingredients'] as List? ?? const []).cast<Map<String, dynamic>>())
              if (i['recipeIngredientId'] is String)
                DraftStepItem(
                  refKey: i['recipeIngredientId'] as String,
                  quantity: _qty(i['quantity']),
                  note: i['note'] as String?,
                ),
          ],
          tools: [
            for (final t in (s['tools'] as List? ?? const []).cast<Map<String, dynamic>>())
              if (t['recipeToolId'] is String)
                DraftStepItem(refKey: t['recipeToolId'] as String, quantity: _qty(t['quantity']), note: t['note'] as String?),
          ],
        ),
    ];
    return RecipeDraft(
      id: json['id'] as String,
      recipeStatus: json['recipeStatus'] as String? ?? 'PERSONAL',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      categoryId: json['categoryId'] as String?,
      difficulty: recipeDifficultyFromApi(json['difficulty'] as String?),
      servings: (json['servings'] as num?)?.toInt() ?? 1,
      manualPrepMinutes: (json['prepTimeMinutes'] as num?)?.toInt() ?? 0,
      manualCookMinutes: (json['cookTimeMinutes'] as num?)?.toInt() ?? 0,
      videoId: json['videoId'] as String?,
      imageIds: (json['imageIds'] as List? ?? const []).cast<String>().toList(),
      ingredients: ingredients,
      tools: tools,
      steps: steps,
    );
  }

  static String _displayName(Map<String, dynamic> json, String nameKey) {
    final name = json[nameKey] as String? ?? '';
    return name.isNotEmpty ? name : (json['rawName'] as String? ?? '');
  }

  /// `RecipeRequest` for `PUT /recipes/{id}`. Only call after [validate]
  /// came back empty. Every row carries `ref` = its editor key, unmatched
  /// rows also `rawName`; step items point at rows by `ref` only.
  Map<String, dynamic> toRequestJson() {
    String? trimOrNull(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    return {
      'categoryId': categoryId,
      'title': title.trim(),
      'description': description.trim(),
      'videoId': videoId,
      'imageIds': imageIds,
      'difficulty': difficulty.name.toUpperCase(),
      'prepTimeMinutes': prepMinutes,
      'cookTimeMinutes': cookMinutes,
      'servings': servings,
      'recipeStatus': recipeStatus,
      'ingredients': [
        for (final i in ingredients)
          {
            'ref': i.key,
            'ingredientId': i.ingredientId,
            if (!i.inCatalog) 'rawName': i.name.trim(),
            'quantity': i.quantity,
            'unit': i.unit.trim(),
            'note': trimOrNull(i.note),
          },
      ],
      'tools': [
        for (final t in tools)
          {
            'ref': t.key,
            'toolId': t.toolId,
            if (!t.inCatalog) 'rawName': t.name.trim(),
            'quantity': t.quantity,
            'note': trimOrNull(t.note),
          },
      ],
      'steps': [
        for (var n = 0; n < steps.length; n++)
          {
            'stepNumber': n + 1,
            'instruction': steps[n].instruction.trim(),
            'durationMinutes': steps[n].durationMinutes,
            'notes': trimOrNull(steps[n].notes),
            'recipeStepType': steps[n].type.api,
            'imageIds': steps[n].imageIds,
            'ingredients': [
              for (final item in steps[n].ingredients)
                if (ingredientByKey(item.refKey) != null)
                  {'ref': item.refKey, 'quantity': item.quantity, 'note': trimOrNull(item.note)},
            ],
            'tools': [
              for (final item in steps[n].tools)
                if (toolByKey(item.refKey) != null)
                  {'ref': item.refKey, 'quantity': item.quantity, 'note': trimOrNull(item.note)},
            ],
          },
      ],
    };
  }
}

enum RecipeDraftSection { info, ingredients, tools, steps }

/// One row of `GET /api/v1/tools?search=` (the tool catalog).
class ToolCandidate {
  const ToolCandidate({required this.id, required this.name});

  final String id;
  final String name;

  factory ToolCandidate.fromJson(Map<String, dynamic> json) =>
      ToolCandidate(id: json['id'] as String, name: json['name'] as String? ?? '');
}

/// One row of `GET /api/v1/recipe-categories`.
class RecipeCategoryOption {
  const RecipeCategoryOption({required this.id, required this.name});

  final String id;
  final String name;
}
