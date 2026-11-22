import 'package:flutter/material.dart';

import '../../ui/widgets.dart';
import 'recipe_editor.dart';

class RecipeEmptyState extends StatelessWidget {
  const RecipeEmptyState({super.key, this.physics});

  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => EmptyState(
    physics: physics,
    icon: Icons.edit_note,
    title: '从一道拿手菜开始',
    message: '记下喜欢的菜，下一餐就交给随机。',
    actionIcon: Icons.add,
    actionLabel: '添加菜谱',
    onAction: () => editRecipe(context),
  );
}
