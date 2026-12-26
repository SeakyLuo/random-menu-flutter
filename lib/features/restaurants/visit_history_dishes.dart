import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import '../../core/models.dart';
import '../../ui/search_field_bar.dart';
import '../../ui/widgets.dart';
import 'restaurant_dish_card.dart';

typedef HistoricalDish = ({Visit visit, VisitDish dish, List<String> paths});

List<Visit> otherVisits(Restaurant restaurant, String? currentVisitId) =>
    restaurant.records.where((visit) => visit.id != currentVisitId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

Iterable<Visit> previousVisits(
  Restaurant restaurant,
  DateTime date,
  String? currentVisitId,
) => otherVisits(
  restaurant,
  currentVisitId,
).where((visit) => visit.date.isBefore(date));

List<HistoricalDish> historicalDishes(Iterable<Visit> visits) {
  final dishes = <String, HistoricalDish>{};
  for (final visit in visits) {
    for (final dish in visit.items) {
      if (!dish.isDish || dish.name.isEmpty) continue;
      final entry = dishes[dish.name];
      if (entry == null) {
        dishes[dish.name] = (visit: visit, dish: dish, paths: dish.imagePaths);
      } else if (entry.paths.isEmpty && dish.imagePaths.isNotEmpty) {
        dishes[dish.name] = (
          visit: entry.visit,
          dish: entry.dish,
          paths: dish.imagePaths,
        );
      }
    }
  }
  return dishes.values.toList();
}

Future<HistoricalDish?> selectHistoricalDish(
  BuildContext context, {
  required List<HistoricalDish> dishes,
  required Set<String> addedNames,
  required MenuCurrency currency,
}) => Navigator.push<HistoricalDish>(
  context,
  MaterialPageRoute(
    builder: (_) => _HistoryDishesPage(
      dishes: dishes,
      addedNames: addedNames,
      currency: currency,
    ),
  ),
);

class _HistoryDishesPage extends StatefulWidget {
  const _HistoryDishesPage({
    required this.dishes,
    required this.addedNames,
    required this.currency,
  });
  final List<HistoricalDish> dishes;
  final Set<String> addedNames;
  final MenuCurrency currency;
  @override
  State<_HistoryDishesPage> createState() => _HistoryDishesPageState();
}

class _HistoryDishesPageState extends State<_HistoryDishesPage> {
  final _search = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Widget _dishCard(BuildContext context, HistoricalDish entry) {
    final dish = entry.dish;
    final added = widget.addedNames.contains(dish.name);
    final package = entry.visit.packageFor(dish);
    final needsPrice =
        package != null || entry.visit.currency != widget.currency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RestaurantDishCard(
          name: dish.name,
          currency: entry.visit.currency,
          paths: entry.paths,
          price: dish.price,
          note: '',
          package: package,
          semanticLabel: added ? '${dish.name}，本次已添加' : '选择${dish.name}',
          onTap: added ? null : () => Navigator.pop(context, entry),
        ),
        const SizedBox(height: 4),
        Text(
          [
            dayLabel(entry.visit.date),
            if (added) '本次已添加' else if (needsPrice) '需填写本次单价',
          ].join(' · '),
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _results(BuildContext context, String value) {
    final bottom =
        SearchFieldBar.clearance(context) +
        MediaQuery.paddingOf(context).bottom;
    final query = value.trim().toLowerCase();
    final choices = widget.dishes
        .where((entry) => entry.dish.name.toLowerCase().contains(query))
        .toList();
    if (choices.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: EmptyState(
          icon: Icons.search,
          title: query.isEmpty ? '还没有历史菜品' : '没有匹配的菜品',
          message: query.isEmpty ? '有历史点单后，可在这里选菜。' : '换个菜名搜索。',
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => MasonryGridView.count(
        primary: true,
        padding: EdgeInsets.fromLTRB(16, 8, 16, bottom),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        crossAxisCount: constraints.maxWidth >= 600 ? 2 : 1,
        crossAxisSpacing: 12,
        mainAxisSpacing: 24,
        itemCount: choices.length,
        itemBuilder: (context, index) => _dishCard(context, choices[index]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: MenuScrollTitle(child: const Text('从历史消费添加'))),
    body: SafeArea(
      top: false,
      bottom: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ValueListenableBuilder(
                valueListenable: _search,
                builder: (context, value, _) => _results(context, value.text),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: SearchFieldBar(
                  controller: _search,
                  focusNode: _focus,
                  hintText: '搜索菜名',
                  autofocus: false,
                  onSubmitted: (_) => _focus.unfocus(),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
