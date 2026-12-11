import 'package:flutter/material.dart';
import '../../ui/menu_bottom_sheet.dart';
import '../../ui/menu_icon.dart';

Future<int?> showRestaurantAddressSheet(
  BuildContext context, {
  required String title,
  required List<String> addresses,
  int? selectedIndex,
}) => showMenuBottomSheet<int>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .6,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: addresses.length,
                itemBuilder: (context, index) {
                  final selected = index == selectedIndex;
                  final row = Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      spacing: 8,
                      children: [
                        MenuIcon(
                          Icons.place_outlined,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                        Expanded(
                          child: Text(
                            addresses[index],
                            style: const TextStyle(fontSize: 14, height: 1.5),
                          ),
                        ),
                        if (selected)
                          MenuIcon(
                            Icons.check,
                            size: 20,
                            color: colors.primary,
                          ),
                      ],
                    ),
                  );
                  if (selectedIndex == null) return row;
                  return Semantics(
                    selected: selected,
                    child: InkWell(
                      onTap: () => Navigator.pop(context, index),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: row,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  },
);
