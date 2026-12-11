import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'glass_surface.dart';
import '../core/tag_path.dart';
import 'menu_field_label.dart';
import 'menu_tag.dart';
import 'widgets.dart';

class HierarchicalTagInput extends StatefulWidget {
  const HierarchicalTagInput({
    super.key,
    required this.selected,
    required this.choices,
    required this.onChanged,
    required this.label,
    required this.limit,
    required this.allowCreate,
    required this.busy,
    this.trailing,
    this.icon,
    this.onPendingChanged,
    this.keepSuggestionOrder = false,
    this.showSuggestionsWhenEmpty = false,
  });

  final List<String> selected, choices;
  final ValueChanged<List<String>> onChanged;
  final String label;
  final int limit;
  final bool allowCreate, busy;
  final Widget? trailing;
  final IconData? icon;
  final ValueChanged<bool>? onPendingChanged;
  final bool keepSuggestionOrder, showSuggestionsWhenEmpty;

  @override
  HierarchicalTagInputState createState() => HierarchicalTagInputState();
}

class HierarchicalTagInputState extends State<HierarchicalTagInput>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _fieldKey = GlobalKey();
  final _layerLink = LayerLink();
  final _emptySuggestions = OverlayPortalController();
  var _direction = OptionsViewOpenDirection.down;
  double _availableHeight = 240;
  bool _hasPendingInput = false;

  @override
  bool get wantKeepAlive => _hasPendingInput;

  List<String> get _choices => {...widget.choices, ...widget.selected}.toList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focus.addListener(_updatePosition);
    _text.addListener(_pendingChanged);
  }

  void _pendingChanged() {
    final hasPendingInput = _text.text.trim().isNotEmpty;
    if (hasPendingInput == _hasPendingInput) return;
    _hasPendingInput = hasPendingInput;
    if (widget.showSuggestionsWhenEmpty) _updatePosition();
    updateKeepAlive();
    widget.onPendingChanged?.call(hasPendingInput);
  }

  Iterable<String> get _unselected =>
      widget.choices.where((tag) => !widget.selected.contains(tag));

  @override
  void didUpdateWidget(covariant HierarchicalTagInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showSuggestionsWhenEmpty &&
        _focus.hasFocus &&
        !_hasPendingInput) {
      _scheduleEmptySuggestions();
    }
  }

  void _scheduleEmptySuggestions() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateEmptySuggestions();
    });
  }

  void _updateEmptySuggestions() {
    final show =
        widget.showSuggestionsWhenEmpty &&
        !widget.busy &&
        _focus.hasFocus &&
        !_hasPendingInput &&
        _unselected.isNotEmpty;
    if (show && !_emptySuggestions.isShowing) _emptySuggestions.show();
    if (!show && _emptySuggestions.isShowing) _emptySuggestions.hide();
  }

  @override
  void didChangeMetrics() => _updatePosition();

  void _updatePosition() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateEmptySuggestions();
      if (!_focus.hasFocus) {
        setState(() {});
        return;
      }
      final box = _fieldKey.currentContext!.findRenderObject()! as RenderBox;
      final media = MediaQuery.of(context);
      final top = box.localToGlobal(Offset.zero).dy;
      final below =
          media.size.height -
          media.viewInsets.bottom -
          media.padding.bottom -
          top -
          box.size.height -
          8;
      final above = top - media.padding.top - kToolbarHeight - 8;
      final up = below < 144 && above > below;
      setState(() {
        _direction = up
            ? OptionsViewOpenDirection.up
            : OptionsViewOpenDirection.down;
        _availableHeight = math.max(0, math.min(240, up ? above : below));
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focus.removeListener(_updatePosition);
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  bool _add(String tag, {bool keepFocus = true}) {
    final remaining = widget.selected
        .where(
          (selected) =>
              !tagPathContains(selected, tag) &&
              !tagPathContains(tag, selected),
        )
        .toList();
    if (remaining.length == widget.limit) {
      showToast(context, '最多添加${widget.limit}个${widget.label}');
      return false;
    }
    widget.onChanged([...remaining, tag]);
    _text.clear();
    if (keepFocus) _focus.requestFocus();
    _updatePosition();
    return true;
  }

  bool commitPending({bool keepFocus = false}) {
    final name = _text.text.trim();
    if (name.isEmpty) return true;
    if (_choices.contains(name)) {
      return _add(name, keepFocus: keepFocus);
    }
    final sameLabels = _choices
        .where((tag) => tagPathLabel(tag) == name)
        .toList();
    if (sameLabels.length == 1) {
      return _add(sameLabels.single, keepFocus: keepFocus);
    }
    if (sameLabels.length > 1) {
      showToast(context, '请选择对应的${widget.label}建议');
      return false;
    }
    if (!widget.allowCreate) {
      showToast(context, '请选择已有${widget.label}');
      return false;
    }
    if (name.length > 20 ||
        RegExp('[,，、]').hasMatch(name) ||
        name.split('/').any((part) => part.isEmpty || part.trim() != part)) {
      showToast(context, '请填写20字以内的完整${widget.label}名称，不含逗号或顿号');
      return false;
    }
    return _add(inferredTagPath(name, _choices), keepFocus: keepFocus);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuFieldLabel(
          widget.label,
          icon: widget.icon,
          trailing: widget.trailing,
          bottomSpacing: 6,
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final field = RawAutocomplete<String>(
              textEditingController: _text,
              focusNode: _focus,
              optionsViewOpenDirection: _direction,
              displayStringForOption: tagPathLabel,
              optionsBuilder: (value) {
                final query = value.text.trim().toLowerCase();
                if (query.isEmpty || widget.busy) return const [];
                final matches = _choices
                    .where(
                      (tag) =>
                          !widget.selected.contains(tag) &&
                          tag.toLowerCase().contains(query),
                    )
                    .toList();
                if (!widget.keepSuggestionOrder) matches.sort();
                bool exact(String tag) =>
                    tagPathLabel(tag).toLowerCase() == query;
                return [
                  ...matches.where(exact),
                  ...matches.where((tag) => !exact(tag)),
                ];
              },
              onSelected: _add,
              fieldViewBuilder: (context, controller, focus, submit) =>
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) => InputDecorator(
                      key: _fieldKey,
                      isFocused: focus.hasFocus,
                      isEmpty: widget.selected.isEmpty && value.text.isEmpty,
                      decoration: InputDecoration(
                        enabled: !widget.busy,
                        contentPadding: const EdgeInsets.all(10),
                      ),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final tag in widget.selected)
                            MenuTag(
                              tagPathLabel(tag),
                              selected: true,
                              removable: true,
                              onRemove: widget.busy
                                  ? null
                                  : () {
                                      widget.onChanged(
                                        widget.selected
                                            .where((item) => item != tag)
                                            .toList(),
                                      );
                                      _updatePosition();
                                    },
                            ),
                          SizedBox(
                            width: math.min(constraints.maxWidth - 20, 180),
                            child: TextField(
                              controller: controller,
                              focusNode: focus,
                              enabled: !widget.busy,
                              style: const TextStyle(fontSize: 15),
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) =>
                                  commitPending(keepFocus: true),
                              onEditingComplete: () {},
                              onTapOutside: (_) => focus.unfocus(),
                              decoration: InputDecoration(
                                hintText: widget.selected.isEmpty
                                    ? '输入${widget.label}'
                                    : '继续输入',
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                filled: false,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              optionsViewBuilder: (context, select, options) => Align(
                alignment: _direction == OptionsViewOpenDirection.up
                    ? Alignment.bottomLeft
                    : Alignment.topLeft,
                child: _optionsPanel(
                  constraints.maxWidth,
                  options.toList(),
                  select,
                ),
              ),
            );
            if (!widget.showSuggestionsWhenEmpty) return field;
            final up = _direction == OptionsViewOpenDirection.up;
            return CompositedTransformTarget(
              link: _layerLink,
              child: OverlayPortal(
                controller: _emptySuggestions,
                overlayChildBuilder: (_) => Positioned(
                  left: 0,
                  top: 0,
                  width: constraints.maxWidth,
                  child: CompositedTransformFollower(
                    link: _layerLink,
                    showWhenUnlinked: false,
                    targetAnchor: up ? Alignment.topLeft : Alignment.bottomLeft,
                    followerAnchor: up
                        ? Alignment.bottomLeft
                        : Alignment.topLeft,
                    child: _optionsPanel(
                      constraints.maxWidth,
                      _unselected.toList(),
                      _add,
                    ),
                  ),
                ),
                child: field,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _optionsPanel(
    double width,
    List<String> options,
    ValueChanged<String> select,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: TextFieldTapRegion(
      child: GlassSurface(
        radius: 12,
        blurSigma: 24,
        tintOpacity: .85,
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: width,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: _availableHeight),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final tag = options[index];
                  return ListTile(
                    dense: true,
                    textColor: Theme.of(context).colorScheme.onSurface,
                    title: Text(tagPathLabel(tag)),
                    onTap: () => select(tag),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
