import 'restaurant_price.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/models.dart';
import '../../ui/menu_icon.dart';
import '../media/photo_widget.dart';
import 'visit_dish_sheet.dart';
import 'restaurant_food_summary.dart';

class VisitFoodList extends StatelessWidget {
  const VisitFoodList({
    super.key,
    required this.restaurantId,
    this.currency = MenuCurrency.cny,
    required this.visitId,
    required this.items,
    required this.packages,
    required this.vertical,
    this.dishesOnly = false,
  });

  final String restaurantId;
  final MenuCurrency currency;
  final String visitId;
  final List<VisitDish> items;
  final List<VisitPackage> packages;
  VisitPackage? packageFor(VisitDish dish) => dish.packageId == null
      ? null
      : packages.firstWhere((p) => p.id == dish.packageId);
  final bool vertical;
  final bool dishesOnly;

  Widget _image(BuildContext context, VisitDish dish, double width) => SizedBox(
    width: width,
    height: vertical ? 78 : 84,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: dish.imagePaths.isEmpty
          ? ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: Center(
                child: MenuIcon(
                  Icons.ramen_dining_outlined,
                  size: 28,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : LocalPhoto(path: dish.imagePaths.first),
    ),
  );

  Widget _fields(BuildContext context, VisitDish dish, bool showRows) {
    final package = packageFor(dish);
    final summary = restaurantFoodSummary(
      dish,
      currency: currency,
      package: package,
    );
    final secondaryStyle = TextStyle(
      fontSize: showRows ? 14 : 12,
      height: 1.5,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    if (showRows) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  dish.name.isEmpty ? '未命名菜品' : dish.name,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (package == null && (dish.price > 0 || dish.quantity > 1)) ...[
                const SizedBox(width: 8),
                Text.rich(
                  dish.price > 0
                      ? priceSpan(
                          currency,
                          dish.price,
                          15,
                          suffix: dish.quantity > 1
                              ? ' × ${dish.quantity}'
                              : '',
                        )
                      : TextSpan(text: '× ${dish.quantity}'),
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
              ],
            ],
          ),
          if (dish.note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('“${dish.note}”', style: secondaryStyle),
          ] else if (package != null) ...[
            const SizedBox(height: 4),
            Text(
              visitPackageLabel(package, currency: currency),
              style: secondaryStyle,
            ),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          dish.name.isEmpty ? '未命名菜品' : dish.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            height: 1.4,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (summary.isNotEmpty)
          Text.rich(
            dish.note.isEmpty && package == null
                ? priceSpan(currency, dish.price, 12)
                : TextSpan(text: summary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: secondaryStyle,
          ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    (int, VisitDish) entry,
    double width, {
    required bool showRows,
  }) {
    final (itemIndex, dish) = entry;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => showVisitDishDetail(
        context,
        restaurantId: restaurantId,
        visitId: visitId,
        itemIndex: itemIndex,
      ),
      child: showRows
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dish.isDish && dish.imagePaths.isNotEmpty) ...[
                  _image(context, dish, 104),
                  const SizedBox(width: 12),
                ],
                Expanded(child: _fields(context, dish, showRows)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _image(context, dish, width),
                const SizedBox(height: 6),
                _fields(context, dish, showRows),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final entry in items.indexed)
        if (!dishesOnly || entry.$2.isDish) entry,
    ];
    final showRows =
        vertical || entries.every((entry) => entry.$2.imagePaths.isEmpty);
    if (showRows) {
      return Column(
        children: [
          for (final (i, entry) in entries.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            _tile(context, entry, 104, showRows: true),
          ],
        ],
      );
    }
    final scaler = MediaQuery.textScalerOf(context);
    final width = math.max(110.0, scaler.scale(84));
    double textHeight(
      String text,
      double size,
      double height,
      FontWeight weight,
    ) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(
            context,
          ).style.copyWith(fontSize: size, height: height, fontWeight: weight),
        ),
        maxLines: 1,
        textScaler: scaler,
        textDirection: Directionality.of(context),
      )..layout(maxWidth: width);
      final result = painter.height;
      painter.dispose();
      return result;
    }

    final height = entries
        .map((entry) => entry.$2)
        .fold<double>(
          0,
          (height, dish) => math.max(
            height,
            90 +
                textHeight(dish.name, 13, 1.4, FontWeight.w500) +
                (restaurantFoodSummary(
                      dish,
                      currency: currency,
                      package: packageFor(dish),
                    ).isNotEmpty
                    ? textHeight(
                        restaurantFoodSummary(
                          dish,
                          currency: currency,
                          package: packageFor(dish),
                        ),
                        12,
                        1.5,
                        FontWeight.w400,
                      )
                    : 0),
          ),
        );
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) => SizedBox(
          width: width,
          child: _tile(context, entries[index], width, showRows: false),
        ),
      ),
    );
  }
}
