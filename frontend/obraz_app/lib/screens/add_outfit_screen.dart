import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/outfit_visual.dart';
import '../widgets/photo_editing.dart';

/// «К нарядам»: 0 — выбор фото/вещей, 1 — редактор, 2 — описание.
class AddOutfitScreen extends StatefulWidget {
  const AddOutfitScreen({super.key, this.existing, this.initialStep = 0, this.savingCandidate = false, this.layoutOnly = false})
      : assert(!layoutOnly || existing != null);
  final Outfit? existing;
  final int initialStep;
  final bool savingCandidate;
  final bool layoutOnly;
  @override
  State<AddOutfitScreen> createState() => _AddOutfitScreenState();
}

class _AddOutfitScreenState extends State<AddOutfitScreen> {
  late int _step = widget.layoutOnly ? 1 : widget.initialStep;
  ClothingCategory? _filter;
  late final List<String> _selected = [...?widget.existing?.items.map((i) => i.id)];
  PickedPhoto? _photo;
  late String? _existingPhoto = widget.existing?.imageUrl;
  bool _saving = false;
  bool _editingPhoto = false;
  bool _removingBackground = false;
  late final _layout = <String, OutfitPartTransform>{...?widget.existing?.layout};
  String? _activePart;
  bool _capture = false;
  final _previewKey = GlobalKey();

  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late Occasion _occasion = widget.existing?.occasion ?? Occasion.casual;
  late final Set<Season> _seasons = {...?widget.existing?.seasons};
  late final List<String> _tags = [...?widget.existing?.tags];

  bool get _hasPhoto => !widget.layoutOnly && (_photo != null || _existingPhoto != null);

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    if (_removingBackground) return;
    final state = context.read<AppState>();
    try {
      final file = await ImagePicker().pickImage(source: src, maxWidth: 1600, maxHeight: 1600, imageQuality: 88);
      if (file == null || !mounted) return;
      final photo = PickedPhoto(await file.readAsBytes(), file.name);
      if (!mounted) return;
      setState(() {
        _photo = photo;
        _existingPhoto = null;
        _removingBackground = true;
      });
      if (src == ImageSource.gallery) {
        final cutout = await state.repo.cutoutPhoto(photo);
        if (mounted) setState(() => _photo = cutout);
      }
    } catch (_) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Не удалось обработать фото'),
            content: Text(_photo == null ? 'Попробуй выбрать другое фото.' : 'Можно продолжить с исходным фото.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Понятно'))],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _removingBackground = false);
    }
  }

  Outfit _preview(AppState state) => Outfit(
        id: widget.existing?.id ?? 'draft',
        candidateId: widget.savingCandidate ? widget.existing?.id : null,
        name: _name.text,
        items: [for (final id in _selected) ?state.itemById(id)],
        imageUrl: widget.layoutOnly ? null : (_photo != null ? 'draft' : _existingPhoto),
        layout: {for (final id in _selected) if (_layout[id] case final part?) id: part},
      );

  Future<void> _save() async {
    final state = context.read<AppState>();
    setState(() => _saving = true);
    final draft = _preview(state)
      ..name = _name.text.trim().isEmpty ? 'Новый наряд' : _name.text.trim()
      ..occasion = _occasion
      ..seasons = {..._seasons}
      ..tags = [..._tags]
      ..note = _note.text.trim().isEmpty ? null : _note.text.trim()
      ..imageUrl = _existingPhoto
      ..favorite = widget.existing?.favorite ?? false;
    try {
      if (widget.existing == null || widget.savingCandidate) {
        await state.createOutfit(draft, photo: _photo);
      } else {
        await state.updateOutfit(draft, photo: _photo, removePhoto: !_hasPhoto && widget.existing!.imageUrl != null);
      }
      state.showToast(widget.existing == null || widget.savingCandidate ? 'Наряд сохранён' : 'Изменения сохранены', draft.name);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSoon(context, 'Не удалось сохранить ($e)');
      }
    }
  }

  Future<void> _saveLayout() async {
    if (_saving) return;
    final state = context.read<AppState>();
    final existing = state.outfitById(widget.existing!.id);
    if (existing == null) return;
    setState(() => _saving = true);
    try {
      final updated = Outfit.fromJson({
        ...existing.toJson(),
        'layout': _preview(state).toJson()['layout'],
      });
      await state.updateOutfit(updated);
      state.showToast('Расположение сохранено', existing.name);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSoon(context, 'Не удалось сохранить расположение');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (_step == 1) return _editor(state);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          PillHeader(title: widget.existing != null && !widget.savingCandidate ? 'Редактировать наряд' : 'Новый наряд',
              dark: true, arrowBack: true, onBack: () => Navigator.maybePop(context)),
          StepTabs(step: _step == 0 ? 0 : 1, onStep: (s) => setState(() => _step = s == 0 ? 0 : (_canNext ? 2 : 0))),
          Expanded(child: _step == 0 ? _select(state) : _describe()),
        ]),
      ),
      bottomNavigationBar: _step == 0 ? _tray(state) : _saveBar(),
    );
  }

  bool get _canNext => !_removingBackground && (_selected.isNotEmpty || _hasPhoto);

  // ---------- шаг выбора ----------
  Widget _select(AppState state) {
    final items = state.items.where((i) => _filter == null || i.category == _filter).toList();
    return CustomScrollView(slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        sliver: SliverList.list(children: [
          Text('Добавить фото', style: AppText.base(size: 17, color: AppColors.ink)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlineButton(label: 'Из галереи', icon: Icons.image_outlined, height: 49, textColor: const Color(0xFF9A4D61), onTap: _removingBackground ? null : () => _pick(ImageSource.gallery))),
            const SizedBox(width: 10),
            Expanded(child: OutlineButton(label: 'Снять фото', icon: Icons.photo_camera_outlined, height: 49, textColor: const Color(0xFF9A4D61), onTap: _removingBackground ? null : () => _pick(ImageSource.camera))),
          ]),
          const SizedBox(height: 22),
          if (_removingBackground) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 5),
            Text('Удаляем фон', style: AppText.base(size: 13, color: AppColors.wine)),
          ],
          Text('Выбрать из гардероба', style: AppText.base(size: 17, color: AppColors.ink)),
          const SizedBox(height: 12),
        ]),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 30,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final c in <ClothingCategory?>[null, ...ClothingCategory.values])
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: SelectPill(
                    label: c?.label ?? 'Все',
                    selected: _filter == c,
                    style: PillStyle.outlined,
                    size: 12.5,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    onTap: () => setState(() => _filter = c),
                  ),
                ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 9, 20, 20),
        sliver: items.isEmpty
            ? SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: Text('В этой категории пока пусто', textAlign: TextAlign.center, style: AppText.base(size: 13, color: AppColors.muted)),
                ),
              )
            : SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 11),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final it = items[i];
                  final sel = _selected.contains(it.id);
                  return ItemTile(
                    imageUrl: it.imageUrl,
                    selected: sel,
                    onTap: () => setState(() => sel ? _selected.remove(it.id) : _selected.add(it.id)),
                  );
                },
              ),
      ),
    ]);
  }

  Widget? _tray(AppState state) {
    if (!_canNext) return null;
    Widget thumb(Widget image, VoidCallback onRemove) => SizedBox(
          width: 80,
          height: 76,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              bottom: 0,
              child: Container(
                width: 70,
                height: 70,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: image,
              ),
            ),
            Positioned(
              right: 0,
              top: -4,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.pink.withValues(alpha: 0.85),
                    border: Border.all(color: AppColors.rose, width: 2),
                  ),
                  child: const Icon(Icons.close, size: 18, color: AppColors.rose),
                ),
              ),
            ),
          ]),
        );
    return Container(
      color: AppColors.pink,
      padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${_selected.length} ${plural(_selected.length, 'выбран', 'выбрано', 'выбрано')}',
            style: AppText.base(size: 17, color: AppColors.wineText)),
        const SizedBox(height: 12),
        SizedBox(
          height: 76,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            if (_hasPhoto)
              thumb(
                _photo != null ? Image.memory(_bytes(), fit: BoxFit.cover) : AppImage(_existingPhoto!, fit: BoxFit.cover),
                () => setState(() {
                  _photo = null;
                  _existingPhoto = null;
                }),
              ),
            for (final id in _selected)
              if (state.itemById(id) case final it?) thumb(AppImage(it.imageUrl), () => setState(() => _selected.remove(id))),
          ]),
        ),
        const SizedBox(height: 16),
        PrimaryButton(label: 'Далее', icon: Icons.chevron_right, onTap: () => setState(() => _step = 1)),
      ]),
    );
  }

  Uint8List _bytes() => _photo?.bytes ?? Uint8List(0);

  Future<void> _editPhoto(PhotoEdit action) async {
    if (_editingPhoto) return;
    if (action == PhotoEdit.rotate && !_hasPhoto) {
      final id = _activePart;
      if (id != null) _adjustPart(id, turns: math.pi / 12);
      return;
    }
    setState(() => _editingPhoto = true);
    try {
      var source = _photo;
      if (source == null && _existingPhoto == null) {
        setState(() => _capture = true);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
        final boundary = _previewKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          source = PickedPhoto(data!.buffer.asUint8List(), 'outfit.png');
        } finally {
          image.dispose();
          if (mounted) setState(() => _capture = false);
        }
      }
      if (!mounted) return;
      final result = await editPhoto(context, source, _existingPhoto, action);
      if (!mounted || result == null) return;
      setState(() {
        _photo = result;
        _existingPhoto = null;
      });
    } catch (_) {
      if (mounted) context.read<AppState>().showToast('Не удалось изменить фото', 'Попробуй ещё раз');
    } finally {
      if (mounted) setState(() { _editingPhoto = false; _capture = false; });
    }
  }

  void _adjustPart(String id, {double factor = 1, double turns = 0}) {
    final part = _layout[id] ?? const OutfitPartTransform();
    setState(() => _layout[id] = OutfitPartTransform(
      x: part.x, y: part.y,
      scale: (part.scale * factor).clamp(0.25, 3).toDouble(),
      rotation: (part.rotation + turns) % (2 * math.pi),
    ));
  }

  OutfitPartTransform _gestureStart = const OutfitPartTransform();
  Offset _gestureOrigin = Offset.zero;

  Widget _editablePart(ClothingItem item, Size canvas, Widget child) {
    final selected = _activePart == item.id && !_capture;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _activePart = item.id),
      onScaleStart: (details) {
        _gestureStart = _layout[item.id] ?? const OutfitPartTransform();
        _gestureOrigin = details.focalPoint;
        setState(() => _activePart = item.id);
      },
      onScaleUpdate: (details) {
        final shift = details.focalPoint - _gestureOrigin;
        setState(() => _layout[item.id] = OutfitPartTransform(
          x: (_gestureStart.x + shift.dx / canvas.width).clamp(-1, 1).toDouble(),
          y: (_gestureStart.y + shift.dy / canvas.height).clamp(-1, 1).toDouble(),
          scale: (_gestureStart.scale * details.scale).clamp(0.25, 3).toDouble(),
          rotation: (_gestureStart.rotation + details.rotation) % (2 * math.pi),
        ));
      },
      child: DecoratedBox(
        decoration: BoxDecoration(border: selected ? Border.all(color: AppColors.rose) : null),
        child: child,
      ),
    );
  }

  // ---------- редактор ----------
  Widget _editor(AppState state) {
    final preview = _preview(state);
    Widget arrow(IconData icon, Color bg, Color fg, VoidCallback? onTap) => Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox.square(dimension: 60, child: Icon(icon, color: fg, size: 30))),
        );
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(
            top: 90,
            bottom: 10,
            child: Center(
              child: LayoutBuilder(builder: (_, c) {
                final h = math.min(c.maxHeight, c.maxWidth / OutfitCollage.aspectRatio);
                if (_photo != null) return Image.memory(_bytes(), height: h, fit: BoxFit.contain);
                return RepaintBoundary(
                  key: _previewKey,
                  child: preview.imageUrl != null
                      ? OutfitVisual(outfit: preview, height: h)
                      : OutfitCollage(
                          items: preview.items, height: h, width: h * OutfitCollage.aspectRatio,
                          layout: preview.layout, showMannequin: !_capture, wrapPart: _editablePart,
                        ),
                );
              }),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: 20,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              arrow(Icons.arrow_back, AppColors.pink, AppColors.rose, _editingPhoto || _saving
                  ? null
                  : widget.layoutOnly ? () => Navigator.pop(context) : () => setState(() => _step = 0)),
              Flexible(child: Text(widget.layoutOnly ? 'Расположение вещей' : 'Фото наряда',
                  textAlign: TextAlign.center, style: AppText.base(size: 16, color: AppColors.wineText))),
              arrow(widget.layoutOnly ? Icons.check : Icons.arrow_forward, AppColors.rose, AppColors.pink,
                  _editingPhoto || _saving ? null : widget.layoutOnly ? _saveLayout : () => setState(() => _step = 2)),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: Container(
        color: AppColors.wine,
        padding: EdgeInsets.fromLTRB(20, 16, 20, 12 + MediaQuery.of(context).padding.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!_hasPhoto) ...[
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: preview.items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, index) {
                  final item = preview.items[index];
                  return SizedBox.square(
                    dimension: 42,
                    child: Tooltip(
                      message: item.name,
                      child: ItemTile(
                        imageUrl: item.imageUrl,
                        selected: _activePart == item.id,
                        onTap: _saving ? null : () => setState(() => _activePart = item.id),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_activePart case final id?)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(tooltip: 'Уменьшить выбранную вещь', color: AppColors.cream, icon: const Icon(Icons.remove), onPressed: () => _adjustPart(id, factor: 0.9)),
                IconButton(tooltip: 'Увеличить выбранную вещь', color: AppColors.cream, icon: const Icon(Icons.add), onPressed: () => _adjustPart(id, factor: 1.1)),
                IconButton(tooltip: 'Повернуть влево', color: AppColors.cream, icon: const Icon(Icons.rotate_left), onPressed: () => _adjustPart(id, turns: -math.pi / 12)),
                if (widget.layoutOnly)
                  IconButton(tooltip: 'Повернуть вправо', color: AppColors.cream, icon: const Icon(Icons.rotate_right), onPressed: () => _adjustPart(id, turns: math.pi / 12)),
                IconButton(tooltip: 'Вернуть исходное положение', color: AppColors.cream, icon: const Icon(Icons.restart_alt),
                    onPressed: () => setState(() => _layout.remove(id))),
              ])
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Выбери вещь или перетащи её', style: AppText.base(size: 12, color: AppColors.cream)),
              ),
          ],
          if (!widget.layoutOnly) Row(children: [
          Expanded(child: TileButton(icon: Icons.crop, label: 'Обрезать', color: AppColors.cream, onTap: _editingPhoto ? null : () => _editPhoto(PhotoEdit.crop))),
          const SizedBox(width: 15),
          Expanded(child: TileButton(icon: Icons.rotate_left, label: 'Повернуть', color: AppColors.cream, onTap: _editingPhoto || (!_hasPhoto && _activePart == null) ? null : () => _editPhoto(PhotoEdit.rotate))),
          const SizedBox(width: 15),
          Expanded(child: TileButton(icon: Icons.tune, label: 'Настроить', color: AppColors.cream, onTap: _editingPhoto ? null : () => _editPhoto(PhotoEdit.brightness))),
          ]),
        ]),
      ),
    );
  }

  // ---------- описание ----------
  Widget _describe() => ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        children: [
          const FieldLabel('Краткое описание'),
          AppTextField(controller: _name, hint: 'Например, моя база'),
          const FieldLabel('Категория'),
          SelectField(
            value: _occasion.label,
            onTap: () async {
              final o = await pickFromSheet(context, title: 'Категория', options: Occasion.values, label: (o) => o.label, selected: _occasion);
              if (o != null) setState(() => _occasion = o);
            },
          ),
          const FieldLabel('Сезон'),
          SeasonPicker(selected: _seasons, onChanged: () => setState(() {})),
          const FieldLabel('Мои теги'),
          TagEditor(tags: _tags, onChanged: () => setState(() {})),
          const FieldLabel('Заметка'),
          AppTextField(controller: _note, hint: 'Куда надеть, с чем сочетать…', maxLines: 4),
        ],
      );

  Widget _saveBar() => Container(
        color: AppColors.bg,
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
        child: PrimaryButton(label: 'Сохранить в гардероб', icon: Icons.check, busy: _saving, onTap: _save),
      );
}
