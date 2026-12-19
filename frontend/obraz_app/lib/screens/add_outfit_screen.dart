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
  const AddOutfitScreen({super.key, this.existing, this.initialStep = 0, this.savingCandidate = false});
  final Outfit? existing;
  final int initialStep;
  final bool savingCandidate;
  @override
  State<AddOutfitScreen> createState() => _AddOutfitScreenState();
}

class _AddOutfitScreenState extends State<AddOutfitScreen> {
  late int _step = widget.initialStep;
  ClothingCategory? _filter;
  late final List<String> _selected = [...?widget.existing?.items.map((i) => i.id)];
  PickedPhoto? _photo;
  late String? _existingPhoto = widget.existing?.imageUrl;
  bool _saving = false;
  bool _editingPhoto = false;
  final _previewKey = GlobalKey();

  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late Occasion _occasion = widget.existing?.occasion ?? Occasion.casual;
  late final Set<Season> _seasons = {...?widget.existing?.seasons};
  late final List<String> _tags = [...?widget.existing?.tags];

  bool get _hasPhoto => _photo != null || _existingPhoto != null;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    final f = await ImagePicker().pickImage(source: src, maxWidth: 1600);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    setState(() {
      _photo = PickedPhoto(bytes, f.name);
      _existingPhoto = null;
    });
  }

  Outfit _preview(AppState state) => Outfit(
        id: widget.existing?.id ?? 'draft',
        candidateId: widget.savingCandidate ? widget.existing?.id : null,
        name: _name.text,
        items: [for (final id in _selected) ?state.itemById(id)],
        imageUrl: _photo != null ? 'draft' : _existingPhoto,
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

  bool get _canNext => _selected.isNotEmpty || _hasPhoto;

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
            Expanded(child: OutlineButton(label: 'Из галереи', icon: Icons.image_outlined, height: 49, textColor: const Color(0xFF9A4D61), onTap: () => _pick(ImageSource.gallery))),
            const SizedBox(width: 10),
            Expanded(child: OutlineButton(label: 'Снять фото', icon: Icons.photo_camera_outlined, height: 49, textColor: const Color(0xFF9A4D61), onTap: () => _pick(ImageSource.camera))),
          ]),
          const SizedBox(height: 22),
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
    final brightness = action == PhotoEdit.brightness ? await pickBrightness(context) : 0.0;
    if (!mounted || brightness == null) return;
    setState(() => _editingPhoto = true);
    try {
      var source = _photo;
      if (source == null && _existingPhoto == null) {
        final boundary = _previewKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          source = PickedPhoto(data!.buffer.asUint8List(), 'outfit.png');
        } finally {
          image.dispose();
        }
      }
      final result = await editPhoto(source, _existingPhoto, action, brightness: brightness);
      if (!mounted) return;
      setState(() {
        _photo = result;
        _existingPhoto = null;
      });
    } catch (_) {
      if (mounted) context.read<AppState>().showToast('Не удалось изменить фото', 'Попробуй ещё раз');
    } finally {
      if (mounted) setState(() => _editingPhoto = false);
    }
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
      backgroundColor: const Color(0xFFFFFCF5),
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(
            top: 90,
            bottom: 10,
            child: Center(
              child: LayoutBuilder(builder: (_, c) {
                final h = c.maxHeight;
                if (_photo != null) return Image.memory(_bytes(), height: h, fit: BoxFit.contain);
                return RepaintBoundary(
                  key: _previewKey,
                  child: OutfitVisual(outfit: preview, height: h, width: preview.imageUrl != null ? null : h * 0.55),
                );
              }),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: 20,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              arrow(Icons.arrow_back, AppColors.pink, AppColors.rose, _editingPhoto ? null : () => setState(() => _step = 0)),
              Text('Фото наряда', style: AppText.base(size: 16, color: AppColors.wineText)),
              arrow(Icons.arrow_forward, AppColors.rose, AppColors.pink, _editingPhoto ? null : () => setState(() => _step = 2)),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: Container(
        color: AppColors.wine,
        padding: EdgeInsets.fromLTRB(20, 16, 20, 12 + MediaQuery.of(context).padding.bottom),
        child: Row(children: [
          Expanded(child: TileButton(icon: Icons.crop, label: 'Обрезать', color: AppColors.cream, onTap: _editingPhoto ? null : () => _editPhoto(PhotoEdit.crop))),
          const SizedBox(width: 15),
          Expanded(child: TileButton(icon: Icons.rotate_left, label: 'Повернуть', color: AppColors.cream, onTap: _editingPhoto ? null : () => _editPhoto(PhotoEdit.rotate))),
          const SizedBox(width: 15),
          Expanded(child: TileButton(icon: Icons.tune, label: 'Настроить', color: AppColors.cream, onTap: _editingPhoto ? null : () => _editPhoto(PhotoEdit.brightness))),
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
