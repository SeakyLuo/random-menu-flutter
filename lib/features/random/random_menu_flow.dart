import 'package:flutter/material.dart';

class RandomMenuFlow extends StatefulWidget {
  const RandomMenuFlow({super.key, required this.menu, required this.meal});

  final Widget Function(BuildContext, VoidCallback) menu;
  final Widget Function(BuildContext, VoidCallback) meal;

  @override
  State<RandomMenuFlow> createState() => _RandomMenuFlowState();
}

class _RandomMenuFlowState extends State<RandomMenuFlow> {
  bool _mealVisible = false;

  void _show(bool meal) => setState(() => _mealVisible = meal);

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260),
    alignment: Alignment.topCenter,
    curve: Curves.easeOutCubic,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Offstage(
          offstage: _mealVisible,
          child: ExcludeFocus(
            excluding: _mealVisible,
            child: TickerMode(
              enabled: !_mealVisible,
              child: widget.menu(context, () => _show(true)),
            ),
          ),
        ),
        if (_mealVisible) widget.meal(context, () => _show(false)),
      ],
    ),
  );
}
