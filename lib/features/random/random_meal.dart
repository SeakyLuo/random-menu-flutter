import 'dart:math';

import '../../core/models.dart';

typedef MealCourse = ({String id, String label});
typedef MealGroups = Map<String, List<Recipe>>;
typedef MealSelection = ({MealGroups existing, MealGroups preview});

MealCounts mealCountsWithDefaults(MealCounts counts) => {
  for (final id in defaultMealCounts.keys) id: 0,
  ...counts,
};

CurrentMeal mealPlanFor(MenuData data) {
  final defaultTemplate = data.preferredMealTemplate;
  final plan =
      data.currentMeal ??
      (
        template: defaultTemplate,
        counts: data.mealTemplates[defaultTemplate] ?? defaultMealCounts,
        limitOverrides: const <String, int?>{},
      );
  return (
    template: plan.template,
    counts: mealCountsWithDefaults(plan.counts),
    limitOverrides: plan.limitOverrides,
  );
}

const _coursePriority = [
  'dessert',
  'fruit',
  'soup',
  'staple',
  'meat',
  'vegetable',
];

List<String> mealRecipeTags(MenuData data) => {
  ...data.recipeTags,
  for (final recipe in data.recipes) ...recipe.tags,
}.toList()..sort();

List<MealCourse> mealCoursesFor(MenuData data, String? template) {
  final defaults = [
    for (final id in defaultMealCounts.keys)
      if (data.mealCourseTagFor(template, id) case final tag?)
        (id: id, label: tag),
  ];
  final usedTags = defaults.map((course) => course.label).toSet();
  return [
    ...defaults,
    for (final tag in mealRecipeTags(data))
      if (!usedTags.contains(tag)) (id: mealTagKey(tag), label: tag),
  ];
}

class MealOptions {
  MealOptions(
    MenuData data,
    bool Function(Recipe) matches,
    this.counts, {
    required String templateName,
    Map<String, int?> limitOverrides = const {},
    Set<String> replacing = const {},
    bool redrawMenu = false,
  }) {
    selectableCourses = mealCoursesFor(data, templateName);
    final defaults = selectableCourses.where(
      (course) => defaultMealCounts.containsKey(course.id),
    );
    final activeCustom = selectableCourses.where(
      (course) =>
          !defaultMealCounts.containsKey(course.id) &&
          counts.containsKey(course.id),
    );
    courses = [...defaults, ...activeCustom];
    final byId = {for (final course in defaults) course.id: course};
    final priority = [
      ...activeCustom,
      for (final id in _coursePriority) ?byId[id],
    ];
    final selected = redrawMenu ? const <String>{} : data.selectedMenu.toSet();
    final limited = data.limitedMealCourses(
      templateName,
      overrides: limitOverrides,
    );
    _remainingLimits = {
      for (final course in courses)
        if (limited.contains(course.id)) course.id: counts[course.id]!,
    };
    final limitedCoursesByTag = <String, List<String>>{};
    for (final course in courses) {
      if (_remainingLimits.containsKey(course.id)) {
        (limitedCoursesByTag[course.label] ??= []).add(course.id);
      }
    }
    candidates = {for (final course in courses) course.id: []};
    for (final recipe in data.recipes) {
      if (replacing.contains(recipe.id)) continue;
      final limitedCourses = {
        for (final tag in recipe.tags) ...?limitedCoursesByTag[tag],
      };
      if (limitedCourses.isNotEmpty) {
        _limitsByRecipe[recipe.id] = limitedCourses;
        if (selected.contains(recipe.id)) {
          _consumeLimits(recipe.id, _remainingLimits);
        }
      }
      final matching = priority
          .where((course) => recipe.tags.contains(course.label))
          .map((course) => course.id)
          .toList();
      if (matching.isEmpty) continue;
      if (selected.contains(recipe.id)) {
        _existing.add(recipe);
      } else if (recipe.hiddenRounds == 0 && matches(recipe)) {
        _candidates.add(recipe);
        for (final id in matching) {
          candidates[id]!.add(recipe);
        }
      }
      _matches[recipe.id] = matching;
    }
  }

  final MealCounts counts;
  late final List<MealCourse> selectableCourses;
  late final List<MealCourse> courses;
  late final MealGroups candidates;
  final _existing = <Recipe>[];
  final _candidates = <Recipe>[];
  final _matches = <String, List<String>>{};
  final _limitsByRecipe = <String, Set<String>>{};
  late final Map<String, int> _remainingLimits;

  bool _fitsLimits(String recipeId, Map<String, int> remaining) =>
      _limitsByRecipe[recipeId]?.every((id) => remaining[id]! > 0) ?? true;

  void _consumeLimits(
    String recipeId,
    Map<String, int> remaining, {
    int units = 1,
  }) {
    for (final id in _limitsByRecipe[recipeId] ?? const <String>{}) {
      remaining[id] = remaining[id]! - units;
    }
  }

  List<Recipe> alternatives(
    String course,
    Recipe replaced,
    Set<String> preview, {
    bool replacingExisting = false,
  }) {
    final remaining = {..._remainingLimits};
    if (replacingExisting) _consumeLimits(replaced.id, remaining, units: -1);
    for (final id in preview) {
      if (id != replaced.id) _consumeLimits(id, remaining);
    }
    return candidates[course]!
        .where(
          (recipe) =>
              !preview.contains(recipe.id) && _fitsLimits(recipe.id, remaining),
        )
        .toList();
  }

  List<Recipe> menuAlternatives(Recipe replaced, Iterable<Recipe> available) {
    final assigned = preview({}).existing.entries
        .where((entry) => entry.value.any((recipe) => recipe.id == replaced.id))
        .firstOrNull;
    final course = assigned?.key ?? _matches[replaced.id]?.first;
    if (course != null) {
      return alternatives(course, replaced, {}, replacingExisting: true);
    }

    final remaining = {..._remainingLimits};
    _consumeLimits(replaced.id, remaining, units: -1);
    return available
        .where((recipe) => _fitsLimits(recipe.id, remaining))
        .toList();
  }

  bool get canRoll =>
      _allocate(_candidates).preview.values.any((group) => group.isNotEmpty);

  bool canReroll(Set<String> previous, Set<String> pinned) =>
      _allocate(
        _candidates.where(
          (recipe) =>
              !previous.contains(recipe.id) && !pinned.contains(recipe.id),
        ),
        pinned: _candidates.where((recipe) => pinned.contains(recipe.id)),
      ).preview.values.any(
        (group) => group.any(
          (recipe) =>
              !previous.contains(recipe.id) && !pinned.contains(recipe.id),
        ),
      );

  MealSelection preview(Set<String> ids) =>
      _allocate(_candidates.where((recipe) => ids.contains(recipe.id)));

  MealSelection roll(Random random, Set<String> previous, Set<String> pinned) {
    final shuffled = List.of(_candidates)..shuffle(random);
    return _allocate(
      shuffled.where(
        (recipe) =>
            !previous.contains(recipe.id) && !pinned.contains(recipe.id),
      ),
      previousCandidates: shuffled.where(
        (recipe) => previous.contains(recipe.id) && !pinned.contains(recipe.id),
      ),
      pinned: _candidates.where((recipe) => pinned.contains(recipe.id)),
    );
  }

  MealSelection _allocate(
    Iterable<Recipe> candidates, {
    Iterable<Recipe> previousCandidates = const [],
    Iterable<Recipe> pinned = const [],
  }) {
    final groups = <String, List<Recipe>>{
      for (final course in courses) course.id: [],
    };

    // Move a previously assigned recipe when it can fill another group.
    // This keeps overlapping tags from counting one dish twice or leaving a slot avoidably empty.
    bool assign(Recipe recipe, Set<String> visited) {
      final matching = _matches[recipe.id]!;
      for (final id in matching) {
        final group = groups[id]!;
        if (!visited.contains(id) && group.length < counts[id]!) {
          group.add(recipe);
          return true;
        }
      }
      for (final id in matching) {
        if (counts[id] == 0 || !visited.add(id)) continue;
        final group = groups[id]!;
        for (var i = 0; i < group.length; i++) {
          if (assign(group[i], visited)) {
            group[i] = recipe;
            return true;
          }
        }
      }
      return false;
    }

    for (final recipe in _existing) {
      assign(recipe, {});
    }

    final remaining = {..._remainingLimits};
    void addCandidates(Iterable<Recipe> recipes) {
      // Preserve random order among recipes drawing on the same number of limits.
      final deferred = <int, List<Recipe>>{};
      for (final recipe in recipes) {
        final limitCount = _limitsByRecipe[recipe.id]?.length ?? 0;
        if (limitCount == 0) {
          assign(recipe, {});
        } else {
          (deferred[limitCount] ??= []).add(recipe);
        }
      }
      for (final weight in deferred.keys.toList()..sort()) {
        for (final recipe in deferred[weight]!) {
          if (_fitsLimits(recipe.id, remaining) && assign(recipe, {})) {
            _consumeLimits(recipe.id, remaining);
          }
        }
      }
    }

    addCandidates(pinned);
    addCandidates(candidates);
    addCandidates(previousCandidates);

    final existingIds = _existing.map((recipe) => recipe.id).toSet();
    return (
      existing: {
        for (final entry in groups.entries)
          entry.key: entry.value
              .where((r) => existingIds.contains(r.id))
              .toList(),
      },
      preview: {
        for (final entry in groups.entries)
          entry.key: entry.value
              .where((r) => !existingIds.contains(r.id))
              .toList(),
      },
    );
  }
}
