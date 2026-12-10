import 'dart:async';

import '../../ui/tag_selection_field.dart';
import '../../ui/menu_icon.dart';
import 'package:flutter/material.dart';
import '../../ui/menu_dialog.dart';
import '../media/media_actions.dart';
import '../../core/menu_store.dart';
import '../../core/record_conflicts.dart';
import '../../core/models.dart';
import '../../ui/widgets.dart';
import 'recipe_dialogs.dart';
import 'recipe_search.dart';
import 'recipe_editor_fields.dart';
import 'recipe_photos.dart';
import '../media/photo_edit_actions.dart';

Future<bool> editRecipe(
  BuildContext context, {
  Recipe? recipe,
  String? initialName,
  String? wantedName,
  bool fromDraft = false,
}) async {
  var editingRecipe = recipe;
  var editingDraft = fromDraft;
  final draft = MenuScope.of(context).data.recipeDraft;
  if (recipe == null && !fromDraft && draft != null) {
    final resume = await showDialog<bool>(
      context: context,
      builder: (context) => MenuDialog(
        title: '继续未完成的菜谱？',
        description:
            '${draft.name.isEmpty ? '之前保存了一份未命名草稿。' : '“${draft.name}”还没有完成。'}'
            '\n也可以新建菜谱，原草稿会保留。',
        actions: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MenuDialogButton(
              label: '继续编辑',
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 10),
            MenuDialogButton(
              label: '新建菜谱',
              role: MenuDialogRole.secondary,
              onPressed: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    );
    if (resume == null || !context.mounted) return false;
    if (resume) {
      editingRecipe = draft;
      editingDraft = true;
    }
  }
  final editor = _RecipeEditor(
    recipe: editingRecipe,
    initialName: initialName,
    wantedName: wantedName,
    fromDraft: editingDraft,
  );
  return await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(builder: (_) => editor),
      ) ==
      true;
}

class _RecipeEditor extends StatefulWidget {
  const _RecipeEditor({
    this.recipe,
    this.initialName,
    this.wantedName,
    required this.fromDraft,
  });
  final bool fromDraft;
  final Recipe? recipe;
  final String? initialName;
  final String? wantedName;
  @override
  State<_RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<_RecipeEditor> {
  late final _name = TextEditingController(
    text: widget.recipe?.name ?? widget.initialName ?? '',
  );
  final _nameFocus = FocusNode();
  Timer? _nameCheckTimer;
  String? _lastCheckedName;
  Recipe? _mergeTarget;
  bool _confirmingDuplicate = false;
  late final _note = TextEditingController(text: widget.recipe?.note ?? '');
  late final _tags = TextEditingController(
    text: widget.recipe?.tags.join('，') ?? '',
  );
  late final List<String> _images = [...?widget.recipe?.imagePaths];
  late bool _favorite = widget.recipe?.favorite ?? false;
  late final _createdAt = widget.recipe?.createdAt ?? DateTime.now();
  bool _saving = false;
  bool _picking = false;
  bool _leaving = false;
  bool get _changed =>
      _mergeTarget != null ||
      _name.text != (widget.recipe?.name ?? widget.initialName ?? '') ||
      _note.text != (widget.recipe?.note ?? '') ||
      _tags.text != (widget.recipe?.tags.join('，') ?? '') ||
      _favorite != (widget.recipe?.favorite ?? false) ||
      _images.join('\n') != (widget.recipe?.imagePaths.join('\n') ?? '');

  @override
  void initState() {
    super.initState();
    _name.addListener(_nameChanged);
    _nameFocus.addListener(_nameFocusChanged);
    _note.addListener(_textChanged);
    _tags.addListener(_textChanged);
  }

  void _textChanged() => setState(() {});

  void _nameChanged() {
    _textChanged();
    _nameCheckTimer?.cancel();
    final name = _name.text.trim();
    if (name == _lastCheckedName) return;
    _lastCheckedName = null;
    if (name.isNotEmpty && _name.value.composing.isCollapsed) {
      _nameCheckTimer = Timer(
        const Duration(milliseconds: 500),
        _checkDuplicateName,
      );
    }
  }

  void _nameFocusChanged() {
    if (_nameFocus.hasFocus) {
      if (!_confirmingDuplicate) {
        _lastCheckedName = null;
      }
    } else {
      _checkDuplicateName();
    }
  }

  Recipe? _duplicateRecipe(List<Recipe> recipes, String name) => recipes
      .where((recipe) => recipe.id != widget.recipe?.id && recipe.name == name)
      .firstOrNull;

  void _checkDuplicateName() {
    _nameCheckTimer?.cancel();
    if (_saving ||
        _picking ||
        _confirmingDuplicate ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final name = _name.text.trim();
    if (name.isEmpty ||
        name == _lastCheckedName ||
        name == _mergeTarget?.name ||
        !_name.value.composing.isCollapsed) {
      return;
    }
    _lastCheckedName = name;
    final duplicate = _duplicateRecipe(
      MenuScope.of(context).data.recipes,
      name,
    );
    if (duplicate != null) _confirmDuplicate(duplicate);
  }

  Future<void> _confirmDuplicate(Recipe duplicate) async {
    _confirmingDuplicate = true;
    _lastCheckedName = duplicate.name;
    final replacesSource = !widget.fromDraft && widget.recipe != null;
    final confirmed = await confirmAction(
      context,
      title: '合并到已有的“${duplicate.name}”？',
      message:
          '合并后的照片、标签和备注会填入当前编辑页，可以继续修改。'
          '${replacesSource ? '保存后，原菜谱会移除，本次菜单会自动更新。' : ''}',
      confirmLabel: '合并菜谱',
      destructive: false,
    );
    if (!mounted) return;
    _confirmingDuplicate = false;
    if (!confirmed) return;
    final merged = Recipe.fromJson(duplicate.toJson());
    mergeRecipe(merged, _snapshot());
    setState(() {
      _mergeTarget = duplicate;
      _images
        ..clear()
        ..addAll(merged.imagePaths);
      _favorite = merged.favorite;
    });
    _tags.text = merged.tags.join('，');
    _note.text = merged.note;
  }

  @override
  void dispose() {
    _nameCheckTimer?.cancel();
    _nameFocus.removeListener(_nameFocusChanged);
    _nameFocus.dispose();
    _name.dispose();
    _note.dispose();
    _tags.dispose();
    super.dispose();
  }

  late final String _editingId = widget.recipe?.id ?? newId();

  Recipe _snapshot() => Recipe(
    id: _editingId,
    name: _name.text.trim(),
    note: _note.text.trim(),
    tags: _manualTags,
    imagePaths: [..._images],
    favorite: _favorite,
    hiddenRounds: widget.recipe?.hiddenRounds ?? 0,
    createdAt: _createdAt,
  );

  List<String> get _manualTags => _selectedTags;

  List<String> get _selectedTags => _tags.text
      .split(RegExp('[,，]'))
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toSet()
      .toList();

  Future<void> _leave() async {
    if (_saving || _picking) return;
    if (_changed) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => MenuDialog(
          title: '保存这次编辑？',
          description: '可以存为草稿，下次接着编辑。',
          actions: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MenuDialogButton(
                label: '保存草稿',
                onPressed: () => Navigator.pop(context, 'draft'),
              ),
              const SizedBox(height: 10),
              MenuDialogButton(
                label: '放弃修改',
                role: MenuDialogRole.destructive,
                backgroundRole: MenuDialogRole.secondary,
                onPressed: () => Navigator.pop(context, 'discard'),
              ),
              const SizedBox(height: 10),
              MenuDialogButton(
                label: '继续编辑',
                role: MenuDialogRole.secondary,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'draft') {
        final store = MenuScope.of(context);
        if (store.data.recipeDraft != null && !widget.fromDraft) {
          if (!await confirmAction(
            context,
            title: '替换现有草稿？',
            message: '只能保存一份草稿，之前的草稿会被当前内容替换。',
            confirmLabel: '替换草稿',
          )) {
            return;
          }
          if (!mounted) return;
        }
        setState(() => _saving = true);
        final success = await performAction(
          context,
          () => store.update(MenuWriteScope.settings, (data) {
            data.recipeDraft = _snapshot();
            if (!widget.fromDraft) data.recipeDraftSourceId = widget.recipe?.id;
          }),
          success: '已保存草稿',
        );
        if (!mounted) return;
        if (!success) {
          setState(() => _saving = false);
          return;
        }
      }
    }
    if (!mounted) return;
    setState(() => _leaving = true);
    Navigator.of(context).pop(false);
  }

  Future<void> _pickImages({bool camera = false}) async {
    setState(() => _picking = true);
    final paths = await choosePhotos(context, camera: camera);
    if (mounted) {
      setState(() {
        _images.addAll(paths);
        _picking = false;
      });
    }
  }

  Future<void> _delete() async {
    final deleted = await deleteRecipe(
      context,
      widget.recipe!,
      onConfirmed: () => setState(() => _saving = true),
    );
    if (!mounted) return;
    if (deleted) {
      setState(() => _leaving = true);
      Navigator.of(context).pop(true);
    } else if (_saving) {
      setState(() => _saving = false);
    }
  }

  Future<void> _photoAction(int index, String action) async {
    if (action == 'cover') {
      setState(() {
        final path = _images.removeAt(index);
        _images.insert(0, path);
      });
    } else if (action == 'remove') {
      setState(() => _images.removeAt(index));
    } else {
      setState(() => _picking = true);
      final cropped = await cropPhoto(context, _images[index]);
      if (!mounted) return;
      setState(() {
        if (cropped != null) _images[index] = cropped;
        _picking = false;
      });
    }
  }

  Future<PhotoEditResult> _editPreviewPhoto(String path, String action) async {
    final index = _images.indexOf(path);
    await _photoAction(index, action);
    return PhotoEditResult(
      path: action == 'remove'
          ? null
          : action == 'cover'
          ? path
          : _images[index],
      coverPath: _images.isEmpty ? null : _images.first,
    );
  }

  Future<void> _save() async {
    if (_saving || _confirmingDuplicate) return;
    final name = _name.text.trim();
    _nameCheckTimer?.cancel();
    if (name.isEmpty) {
      showToast(context, '请填写菜名');
      return;
    }
    final store = MenuScope.of(context);
    final mergeTarget = _mergeTarget?.name == name ? _mergeTarget : null;
    if (mergeTarget == null) {
      final duplicate = _duplicateRecipe(store.data.recipes, name);
      if (duplicate != null) {
        await _confirmDuplicate(duplicate);
        return;
      }
    }
    final tags = _manualTags;
    if (tags.length > 10) {
      if (mergeTarget == null) {
        showToast(context, '每道菜最多添加10个标签');
        return;
      }
      final selected = await chooseMergeTags(context, tags);
      if (!mounted || selected == null) return;
      _tags.text = selected.join('，');
    }
    if (tags.isEmpty) {
      if (!store.data.autoTag) {
        showToast(context, '请添加至少1个标签');
        return;
      }
      setState(() => _saving = true);
      late List<String> suggestions;
      final matched = await performAction(context, () async {
        suggestions = await store.data.inferRecipeTags(name);
      });
      if (!mounted) return;
      setState(() => _saving = false);
      if (!matched) return;
      if (suggestions.isEmpty) {
        showToast(context, '没有匹配到标签，请手动添加至少1个标签');
      } else {
        _tags.text = suggestions.join('，');
        showToast(
          context,
          suggestions.length > 10 ? '已自动添加标签，请保留最多10个' : '已自动添加标签，请确认后保存',
        );
      }
      return;
    }
    final savedId =
        widget.fromDraft &&
            store.data.recipeDraftSourceId != null &&
            !store.data.recipes.any(
              (r) => r.id == store.data.recipeDraftSourceId,
            )
        ? newId()
        : _editingId;
    setState(() => _saving = true);
    final success = await performAction(
      context,
      () => store.update(
        MenuWriteScope(
          recipeIds: {
            _editingId,
            savedId,
            if (mergeTarget != null) mergeTarget.id,
          },
        ),
        (draft) {
          if (widget.recipe != null && !widget.fromDraft) {
            requireUnchangedRecord(
              widget.recipe!.toJson(),
              draft.recipes
                  .where((r) => r.id == widget.recipe!.id)
                  .firstOrNull
                  ?.toJson(),
              ignored: {
                'hiddenRounds',
                if (_favorite == widget.recipe!.favorite) 'favorite',
              },
            );
          }
          final recipe = _snapshot();
          if (widget.fromDraft &&
              draft.recipeDraftSourceId != null &&
              !draft.recipes.any((r) => r.id == draft.recipeDraftSourceId)) {
            recipe.id = savedId;
          }
          if (mergeTarget != null) {
            final index = draft.recipes.indexWhere(
              (r) => r.id == mergeTarget.id,
            );
            final target = index == -1 ? null : draft.recipes[index];
            requireUnchangedRecord(
              mergeTarget.toJson(),
              target?.toJson(),
              ignored: {'hiddenRounds'},
            );
            draft.recipes[index] = recipe
              ..id = mergeTarget.id
              ..createdAt = mergeTarget.createdAt
              ..hiddenRounds = target!.hiddenRounds;
            if (widget.recipe != null && _editingId != mergeTarget.id) {
              draft.recipes.removeWhere((r) => r.id == savedId);
              draft.selectedMenu = draft.selectedMenu
                  .map((id) => id == savedId ? mergeTarget.id : id)
                  .toSet()
                  .toList();
            }
            if (draft.recipeDraft?.id == savedId || widget.fromDraft) {
              draft.recipeDraft = null;
              draft.recipeDraftSourceId = null;
            }
          } else {
            final index = draft.recipes.indexWhere((r) => r.id == recipe.id);
            if (index == -1) {
              draft.recipes.add(recipe);
            } else {
              if (!widget.fromDraft && _favorite == widget.recipe?.favorite) {
                recipe.favorite = draft.recipes[index].favorite;
              }
              recipe.hiddenRounds = draft.recipes[index].hiddenRounds;
              draft.recipes[index] = recipe;
            }
            if (widget.fromDraft || draft.recipeDraftSourceId == recipe.id) {
              draft.recipeDraft = null;
              draft.recipeDraftSourceId = null;
            }
          }
          draft.recipeTags = {...draft.recipeTags, ...recipe.tags}.toList();
          if (widget.wantedName != null) draft.toCook.remove(widget.wantedName);
        },
      ),
      success: mergeTarget == null ? '菜谱已保存' : '菜谱已合并',
    );
    if (!mounted) return;
    if (success) {
      setState(() => _leaving = true);
      Navigator.of(context).pop(true);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _picking;
    return PopScope(
      canPop: _leaving || (!_changed && !busy),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: MenuScrollTitle(
            child: Text(
              widget.fromDraft
                  ? '编辑草稿'
                  : widget.recipe == null
                  ? '添加菜谱'
                  : '编辑菜谱',
            ),
          ),
          leading: IconButton(
            tooltip: '返回',
            onPressed: busy ? null : _leave,
            icon: const MenuIcon(Icons.arrow_back),
          ),
          actions: [
            IconButton(
              tooltip: _favorite ? '取消收藏' : '收藏',
              isSelected: _favorite,
              onPressed: busy
                  ? null
                  : () => setState(() => _favorite = !_favorite),
              icon: MenuIcon(
                _favorite ? Icons.favorite : Icons.favorite_border,
                size: 23,
                color: _favorite
                    ? const Color(0xffef4762)
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (widget.recipe != null && !widget.fromDraft)
              IconButton(
                tooltip: '删除菜谱',
                onPressed: busy ? null : _delete,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                icon: const MenuIcon(Icons.delete_outline, size: 22),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : _save,
                    child: Text(
                      _saving ? '正在保存…' : '保存菜谱',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              primary: true,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              children: [
                const MenuFieldLabel('菜名', isRequired: true),
                TextField(
                  controller: _name,
                  focusNode: _nameFocus,
                  style: const TextStyle(fontSize: 15),
                  enabled: !busy,
                  textInputAction: TextInputAction.next,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    hintText: '例如：番茄炒蛋',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 24),
                EditorPhotoFields(
                  paths: _images,
                  busy: busy,
                  onPick: (camera) => _pickImages(camera: camera),
                  onAction: _photoAction,
                  onReorder: (from, to) => setState(() {
                    final path = _images.removeAt(from);
                    _images.insert(to, path);
                  }),
                  onOpen: (index) => showRecipePhotos(
                    context,
                    _images,
                    index,
                    onEdit: _editPreviewPhoto,
                  ),
                ),
                const SizedBox(height: 24),
                TagSelectionField(
                  selected: _selectedTags,
                  choices: orderedRecipeTags(MenuScope.of(context).data),
                  busy: busy,
                  onChanged: (tags) => _tags.text = tags.join('，'),
                ),
                const SizedBox(height: 24),
                const MenuFieldLabel('备注'),
                TextField(
                  controller: _note,
                  style: const TextStyle(fontSize: 15, height: 1.6),
                  enabled: !busy,
                  minLines: 3,
                  maxLines: 12,
                  maxLength: 10000,
                  decoration: const InputDecoration(
                    hintText: '记下用料、做法或小贴士…',
                    counterText: '',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
