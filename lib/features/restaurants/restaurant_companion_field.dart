import 'package:flutter/material.dart';
import '../../ui/menu_field_label.dart';
import '../../ui/menu_suggestion_input.dart';
import '../../ui/menu_tag.dart';

class RestaurantCompanionField extends StatelessWidget {
  const RestaurantCompanionField({
    super.key,
    required this.controller,
    required this.choices,
    required this.selected,
    required this.onSelected,
    required this.onRemove,
  });
  final TextEditingController controller;
  final List<String> choices;
  final List<String> selected;
  final ValueChanged<String> onSelected;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const MenuFieldLabel(
        '饭搭子',
        icon: Icons.people_outline,
        minHeight: 44,
        bottomSpacing: 4,
      ),
      MenuSuggestionInput(
        controller: controller,
        choices: choices.where((name) => !selected.contains(name)).toList(),
        onSelected: onSelected,
        suggestionLimit: 10,
        commaSeparated: true,
        showSuggestionsWhenEmpty: true,
        adaptToAvailableSpace: true,
        hintText: '不用写自己，用“，”分隔人名',
        inlineLeading: [
          for (final (index, name) in selected.indexed)
            MenuTag(
              name,
              selected: true,
              removable: true,
              onRemove: () => onRemove(index),
            ),
        ],
      ),
    ],
  );
}
