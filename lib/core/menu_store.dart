import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'models.dart';
import 'menu_database.dart';
import 'menu_write_scope.dart';
export 'menu_write_scope.dart';
import 'menu_sql_statement.dart';
import 'photo_storage.dart';

class MenuStore extends ChangeNotifier {
  MenuStore._(this.directory, this._database, this._data, this._photos);
  PhotoStorage _photos;
  PhotoStorage get photos => _photos;
  MenuDatabase _database;
  final Directory directory;
  MenuData _data;
  MenuData get data => _data;
  Future<void> _pending = Future.value();
  int _restoreVersion = 0;

  static Future<MenuStore> open({Directory? supportDirectory}) async {
    final root = supportDirectory ?? await getApplicationSupportDirectory();
    final directory = Directory('${root.path}/random_menu');
    await directory.create(recursive: true);
    final (snapshot, photos) = await (
      () async {
        final database = await MenuDatabase.open(directory);
        return (database, await database.readForStartup());
      }(),
      PhotoStorage.open(directory),
    ).wait;
    return MenuStore._(directory, snapshot.$1, snapshot.$2, photos);
  }

  Future<void> reload({MenuWriteScope scope = MenuWriteScope.all}) =>
      _scheduleSql(() async {
        final data = await _database.read(scope: scope, current: _data);
        _data = data;
        notifyListeners();
      });

  Future<void> restoreFromDisk({
    required Future<void> Function() install,
    required Future<void> Function() rollback,
    required Future<void> Function() commit,
  }) => _scheduleSql(() async {
    await _database.close();
    MenuDatabase? restored;
    try {
      await install();
      restored = await MenuDatabase.open(directory, restoring: true);
      final data = await restored.readForStartup(resetHiddenRounds: false);
      final photos = await PhotoStorage.open(directory);
      await commit();
      _database = restored;
      _photos = photos;
      _data = data;
      _restoreVersion++;
    } catch (_) {
      await restored?.close();
      await rollback();
      _database = await MenuDatabase.open(directory);
      rethrow;
    }
    notifyListeners();
  });

  // Serialize edits and publish only after the complete snapshot is on disk.
  Future<void> update(
    MenuWriteScope scope,
    void Function(MenuData draft) edit, {
    Future<void>? publishAfter,
  }) {
    return _scheduleWrite(() async {
      final draft = await _database.edit(_data, scope, edit);
      if (publishAfter != null) await publishAfter;
      _data = draft;
      notifyListeners();
    });
  }

  Future<void> replace(MenuData source, {void Function()? checkCurrent}) =>
      update(MenuWriteScope.all, (draft) {
        checkCurrent?.call();
        draft.recipePositions = {};
        draft.restaurantPositions = {};
        draft.recipeTagIds = {};
        draft.restaurantCategoryIds = {};
        draft.recipes = source.recipes;
        draft.restaurants = source.restaurants;
        draft.toCook = source.toCook;
        draft.toEat = source.toEat;
        draft.dislikes = source.dislikes;
        draft.note = source.note;
        draft.themeMode = source.themeMode;
        draft.autoTag = source.autoTag;
        draft.tagRules = source.tagRules;
        draft.literalTagRuleTags = source.literalTagRuleTags;
        draft.tagRuleExclusions = source.tagRuleExclusions;
        draft.tagRuleCreatedAt = source.tagRuleCreatedAt;
        draft.legacyTagRuleIds = source.legacyTagRuleIds;
        draft.selectedMenu = source.selectedMenu;
        draft.currentMeal = source.currentMeal;
        draft.mealCourseTags = source.mealCourseTags;
        draft.homeMealTemplateLabel = source.homeMealTemplateLabel;
        draft.defaultMealTemplate = source.defaultMealTemplate;
        draft.mealTemplates = source.mealTemplates;
        draft.mealTemplateCourseTags = source.mealTemplateCourseTags;
        draft.mealTemplateLimits = source.mealTemplateLimits;
        draft.mealDefaultLimits = source.mealDefaultLimits;
        draft.recipeDraft = source.recipeDraft;
        draft.recipeDraftSourceId = source.recipeDraftSourceId;
        draft.legacyImagePaths = source.legacyImagePaths;
        draft.recipeTags = source.recipeTags;
        if (draft.needsMealTagSetup) draft.prepareMealTags();
        draft.restaurantCategories = source.restaurantCategories;
        draft.recipeSearchHistory = source.recipeSearchHistory;
        draft.restaurantSearchHistory = source.restaurantSearchHistory;
        draft.recipeTagSort = source.recipeTagSort;
        draft.patternTagRules = source.patternTagRules;
        draft.patternTagRuleCreatedAt = source.patternTagRuleCreatedAt;
      });

  Future<void> updateRestaurantDetails({
    required Map<String, dynamic> before,
    required Restaurant details,
    required bool updateFavorite,
  }) {
    return _scheduleWrite(() async {
      final saved = await _database.editRestaurantDetails(
        before: before,
        details: details,
        updateFavorite: updateFavorite,
      );
      final current = _data.restaurants.firstWhere((r) => r.id == details.id);
      saved.restaurant.records = [
        for (final visit in current.records)
          if (saved.changedAddresses.containsKey(visit.addressId))
            Visit(
              id: visit.id,
              date: visit.date,
              totalCost: visit.totalCost,
              currency: visit.currency,
              addressId: visit.addressId,
              address: saved.changedAddresses[visit.addressId]!,
              autoCost: visit.autoCost,
              isTakeaway: visit.isTakeaway,
              items: visit.items,
              coupons: visit.coupons,
              packages: visit.packages,
              companions: visit.companions,
              note: visit.note,
              dishes: visit.dishes,
              imagePaths: visit.imagePaths,
            )
          else
            visit,
      ];
      _data.restaurants = [
        for (final restaurant in _data.restaurants)
          restaurant.id == details.id ? saved.restaurant : restaurant,
      ];
      _data.restaurantCategories = saved.categories;
      _data.restaurantCategoryIds = saved.categoryIds;
      notifyListeners();
    });
  }

  Future<Map<String, Object?>> inspectSqlDatabase() =>
      _scheduleSql(() => _database.inspectSql());

  Future<Map<String, Object?>> querySql(
    MenuSqlStatement statement,
    List<Object?> parameters,
    int limit,
    int offset,
  ) => _scheduleSql(
    () => _database.querySql(statement, parameters, limit, offset),
  );

  Future<Map<String, Object?>> executeSql(
    List<({MenuSqlStatement statement, List<Object?> parameters})> statements,
  ) => _scheduleWrite(() async {
    final saved = await _database.executeSql(statements);
    _data = saved.data;
    notifyListeners();
    return saved.result;
  });

  Future<T> _scheduleWrite<T>(Future<T> Function() action) {
    final version = _restoreVersion;
    return _scheduleSql(() {
      if (version != _restoreVersion) {
        throw StateError('数据已恢复，请重新打开页面后再保存。');
      }
      return action();
    });
  }

  Future<T> _scheduleSql<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    // Continue the queue; the original future still delivers errors to MCP.
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<String> keepImage(String source) async {
    if (source.startsWith('${directory.path}/')) return source;
    return photos.keep(source);
  }
}

class MenuScope extends InheritedNotifier<MenuStore> {
  const MenuScope({super.key, required MenuStore store, required super.child})
    : super(notifier: store);
  static MenuStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MenuScope>()!.notifier!;
}
