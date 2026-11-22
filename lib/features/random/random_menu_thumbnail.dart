import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../core/models.dart';
import 'random_recipe_card.dart';

class RandomMenuThumbnail extends StatelessWidget {
  const RandomMenuThumbnail({
    super.key,
    required this.recipe,
    required this.width,
    required this.enabled,
    required this.canDrop,
    required this.onOpen,
    required this.onDragStarted,
    required this.onDragEnd,
    required this.onRemove,
  });

  static const nameSize = 11.0;
  static const nameLineHeight = 1.4;
  static const _radius = BorderRadius.all(Radius.circular(9));

  final Recipe recipe;
  final double width;
  final bool enabled;
  final ValueNotifier<bool> canDrop;
  final VoidCallback onOpen, onDragStarted, onRemove;
  final ValueChanged<bool> onDragEnd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tile = Material(
      type: MaterialType.transparency,
      borderRadius: _radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: _radius,
        highlightColor: colors.onSurface.withValues(alpha: .06),
        splashColor: colors.onSurface.withValues(alpha: .08),
        onTap: enabled ? onOpen : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: width,
              child: ClipRRect(
                borderRadius: _radius,
                child: RecipeCover(recipe: recipe, placeholderIconSize: 24),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              recipe.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: nameSize,
                height: nameLineHeight,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    return SizedBox(
      width: width,
      child: Semantics(
        customSemanticsActions: enabled
            ? {const CustomSemanticsAction(label: '移出菜单'): onRemove}
            : null,
        child: Draggable<String>(
          data: recipe.id,
          affinity: Axis.vertical,
          maxSimultaneousDrags: enabled ? 1 : 0,
          rootOverlay: true,
          onDragStarted: onDragStarted,
          onDragEnd: (details) => onDragEnd(details.wasAccepted),
          childWhenDragging: Opacity(opacity: .25, child: tile),
          feedback: SizedBox(
            width: width,
            height: width,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Material(
                    elevation: 6,
                    color: colors.surface,
                    borderRadius: _radius,
                    clipBehavior: Clip.antiAlias,
                    child: RecipeCover(recipe: recipe, placeholderIconSize: 20),
                  ),
                ),
                Positioned(
                  top: width + 6,
                  left: -12,
                  right: -12,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: canDrop,
                    builder: (context, ready, _) => ready
                        ? Center(
                            child: Material(
                              color: colors.inverseSurface,
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  '松开移出菜单',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: colors.onInverseSurface,
                                      ),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
          child: tile,
        ),
      ),
    );
  }
}
