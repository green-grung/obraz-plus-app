import 'dart:async';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/repository.dart' show ApiException;
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/photo_editing.dart';
import 'appearance_screens.dart' show hexColor;

enum _Phase { empty, processing, failed, done }

/// «В гардероб»: шаг 1 — фото (удаление фона ИИ), шаг 2 — описание.
/// С [existing] работает как редактирование вещи.
class AddItemScreen extends StatefulWidget {
  const AddItemScreen({super.key, this.existing, this.initialStep = 0, this.initialCategory});
  final ClothingItem? existing;
  final int initialStep;
  final ClothingCategory? initialCategory;

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  late int _step = widget.initialStep;
  late _Phase _phase = widget.existing != null ? _Phase.done : _Phase.empty;
  PickedPhoto? _photo;
  ClothingItem? _draft; // вещь, созданная сервером после загрузки фото
  bool _saving = false;
  bool _cancelled = false;
  bool _editingPhoto = false;
  bool _edited = false;
  bool _cutout = false;
  bool _removingBackground = false;
  String? _photoError;

  // поля описания
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late ClothingCategory _category = widget.existing?.category ?? widget.initialCategory ?? ClothingCategory.top;
  late String? _kind = widget.existing?.kind;
  late NamedColor? _color = NamedColor.byName(widget.existing?.colorName) ??
      (widget.existing?.colorName != null ? NamedColor(widget.existing!.colorName!, widget.existing!.colorHex ?? '#CCCCCC') : null);
  late String? _material = widget.existing?.material;
  late final Set<Season> _seasons = {...?widget.existing?.seasons};
  late final List<String> _tags = [...?widget.existing?.styleTags];

  bool get _isEdit => widget.existing != null;
  ClothingItem? get _current => _draft ?? widget.existing;

  @override
  void dispose() {
    _cancelled = true;
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 88,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      _photo = PickedPhoto(bytes, file.name);
      _edited = false;
      _cutout = false;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _photo = null;
        _photoError = 'Не удалось открыть фото. Выбери другой файл.';
        _phase = _Phase.failed;
      });
      return;
    }
    await _process(removeBackground: true);
  }

  Future<void> _process({required bool removeBackground}) async {
    final photo = _photo;
    if (photo == null) return;
    final state = context.read<AppState>();
    final old = _draft;
    setState(() {
      _photoError = null;
      _removingBackground = removeBackground;
      _phase = _Phase.processing;
    });
    try {
      final item = await state.uploadClothing(photo, removeBackground: removeBackground, isCancelled: () => _cancelled);
      if (!mounted) {
        await state.deleteClothing(item.id, silent: true);
        return;
      }
      if (old != null) await state.deleteClothing(old.id, silent: true);
      if (!mounted) return;
      setState(() {
        _draft = item;
        _cutout = item.backgroundRemoved;
        _phase = _Phase.done;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() {
        _photoError = error.message;
        _phase = _Phase.failed;
      });
    } on TimeoutException {
      if (mounted) setState(() {
        _photoError = 'Сервер не ответил вовремя. Попробуй загрузить фото ещё раз.';
        _phase = _Phase.failed;
      });
    } catch (_) {
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  Future<void> _editPhoto(PhotoEdit action) async {
    final url = _current?.imageUrl;
    if (url == null || _editingPhoto) return;
    setState(() => _editingPhoto = true);
    try {
      final result = await editPhoto(context, _edited ? _photo : null, url, action);
      if (!mounted || result == null) return;
      setState(() {
        _photo = result;
        _edited = true;
        _cutout = _current?.backgroundRemoved ?? false;
      });
    } catch (_) {
      if (mounted) context.read<AppState>().showToast('Не удалось изменить фото', 'Попробуй ещё раз');
    } finally {
      if (mounted) setState(() => _editingPhoto = false);
    }
  }

  Future<void> _discardDraft() async {
    final d = _draft;
    if (d != null) await context.read<AppState>().deleteClothing(d.id, silent: true);
  }

  Future<void> _save() async {
    final base = _current;
    if (base == null) return;
    final state = context.read<AppState>();
    setState(() => _saving = true);
    try {
      var draft = base;
      if (_edited && _photo != null) {
        final previous = _draft;
        draft = await state.uploadClothing(_photo!, removeBackground: false, backgroundRemoved: _cutout);
        _draft = draft;
        _edited = false;
        if (previous != null) await state.deleteClothing(previous.id, silent: true);
      }
      final item = ClothingItem.fromJson(draft.toJson())
      ..name = _name.text.trim().isEmpty ? (_kind ?? _category.label) : _name.text.trim()
      ..category = _category
      ..kind = _kind
      ..colorName = _color?.name
      ..colorHex = _color?.hex
      ..material = _material
      ..seasons = {..._seasons}
      ..styleTags = [..._tags]
      ..note = _note.text.trim().isEmpty ? null : _note.text.trim();
      final saved = await state.saveClothing(item,
          replacePhotoFor: _draft != null ? widget.existing?.id : null);
      _draft = null;
      state.showToast(_isEdit ? 'Изменения сохранены' : 'Вещь в гардеробе', saved.name);
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSoon(context, 'Не удалось сохранить ($e)');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && result == null) _discardDraft();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(children: [
            PillHeader(title: _isEdit ? 'Редактировать вещь' : 'Новая вещь', dark: true, arrowBack: true, onBack: () => Navigator.maybePop(context)),
            StepTabs(step: _step, onStep: (s) => setState(() => _step = s == 1 && _phase != _Phase.done ? 0 : s)),
            Expanded(child: _step == 0 ? _photoStep() : _describeStep()),
          ]),
        ),
        bottomNavigationBar: _bottomBar(),
      ),
    );
  }

  Widget? _bottomBar() {
    if (_step == 0 && _phase == _Phase.failed) return null;
    final button = _step == 0
        ? PrimaryButton(
            label: 'Далее',
            icon: Icons.chevron_right,
            onTap: _phase == _Phase.done && !_editingPhoto ? () => setState(() => _step = 1) : null,
          )
        : PrimaryButton(label: 'Сохранить в гардероб', icon: Icons.check, busy: _saving, onTap: _save);
    return Container(
      color: AppColors.bg,
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
      child: button,
    );
  }

  // ---------- шаг 1 ----------
  Widget _photoStep() {
    final busy = _phase == _Phase.processing || _editingPhoto;
    final imageUrl = _current?.imageUrl;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      children: [
        Text('Добавить фото',
            style: AppText.base(size: 17, color: _phase == _Phase.done || _phase == _Phase.empty ? AppColors.ink : AppColors.muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlineButton(label: 'Из галереи', icon: Icons.image_outlined, height: 49, color: AppColors.creamAlt, textColor: const Color(0xFF9A4D61),
                onTap: busy ? null : () => _pick(ImageSource.gallery)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlineButton(label: 'Снять фото', icon: Icons.photo_camera_outlined, height: 49, color: AppColors.creamAlt, textColor: const Color(0xFF9A4D61),
                onTap: busy ? null : () => _pick(ImageSource.camera)),
          ),
        ]),
        const SizedBox(height: 13),
        Container(
          height: 327,
          decoration: BoxDecoration(color: AppColors.pinkSoft, borderRadius: BorderRadius.circular(30)),
          clipBehavior: Clip.antiAlias,
          child: Stack(alignment: Alignment.center, children: [
            Container(width: 233, height: 255, decoration: const BoxDecoration(color: AppColors.pinkCircle, shape: BoxShape.circle)),
            if (_phase == _Phase.empty)
              Text('Сфотографируй вещь\nили выбери фото из галереи',
                  textAlign: TextAlign.center, style: AppText.base(size: 13, color: AppColors.wine, height: 1.4))
            else if (_phase != _Phase.failed && (_photo != null || imageUrl != null))
              Opacity(
                opacity: _phase == _Phase.done ? 1 : 0.35,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(40, 34, 40, 38),
                  child: _phase == _Phase.done && imageUrl != null && !_edited
                      ? AppImage(imageUrl)
                      : Image.memory(_photoBytes(), fit: BoxFit.contain),
                ),
              ),
            if (_phase == _Phase.processing)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: StatusCard(title: _removingBackground ? 'Удаляем фон' : 'Загружаем фото', subtitle: 'Это может занять несколько секунд'),
              ),
            if (_phase == _Phase.failed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: StatusCard(
                  title: _photoError == null ? 'Не удалось удалить фон' : 'Не удалось добавить фото',
                  subtitle: _photoError ?? 'Попробуй ещё раз или продолжи с исходным фото',
                  error: true,
                ),
              ),
            if (_phase == _Phase.done && (_current?.backgroundRemoved ?? false))
              const Positioned(left: 14, bottom: 17, child: CheckBadge('Фон удалён автоматически')),
          ]),
        ),
        const SizedBox(height: 13),
        if (_phase == _Phase.failed && _photo != null) ...[
          PrimaryButton(label: 'Повторить обработку', onTap: () => _process(removeBackground: true)),
          const SizedBox(height: 10),
          OutlineButton(label: 'Продолжить с исходным фото', color: AppColors.creamAlt, onTap: () => _process(removeBackground: false)),
        ],
        if (_phase == _Phase.done)
          CreamCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Редактировать фото', style: AppText.base(size: 15, color: AppColors.ink)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TileButton(icon: Icons.crop, label: 'Обрезать', onTap: busy ? null : () => _editPhoto(PhotoEdit.crop))),
                const SizedBox(width: 7),
                Expanded(child: TileButton(icon: Icons.rotate_left, label: 'Повернуть', onTap: busy ? null : () => _editPhoto(PhotoEdit.rotate))),
                const SizedBox(width: 7),
                Expanded(child: TileButton(icon: Icons.tune, label: 'Настроить', onTap: busy ? null : () => _editPhoto(PhotoEdit.brightness))),
              ]),
            ]),
          ),
      ],
    );
  }

  Uint8List _photoBytes() => _photo?.bytes ?? Uint8List(0);

  // ---------- шаг 2 ----------
  Widget _describeStep() => ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        children: [
          const FieldLabel('Краткое описание'),
          AppTextField(controller: _name, hint: 'Например, вязаный джемпер'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const FieldLabel('Категория'),
                SelectField(
                  value: _category.label,
                  onTap: () async {
                    final c = await pickFromSheet(context, title: 'Категория', options: ClothingCategory.values, label: (c) => c.label, selected: _category);
                    if (c != null) {
                        setState(() {
                          if (c != _category) _kind = null;
                          _category = c;
                        });
                      }
                  },
                ),
              ]),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const FieldLabel('Тип одежды'),
                SelectField(
                  value: _kind,
                  placeholder: 'Выбрать',
                  onTap: () async {
                    final k = await pickFromSheet(context, title: 'Тип одежды', options: _category.kinds, label: (k) => k, selected: _kind);
                    if (k != null) setState(() => _kind = k);
                  },
                ),
              ]),
            ),
          ]),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const FieldLabel('Цвет'),
                SelectField(
                  value: _color?.name,
                  placeholder: 'Выбрать',
                  leading: _color == null ? null : ColorDot(hexColor(_color!.hex)),
                  onTap: () async {
                    final c = await pickFromSheet(context,
                        title: 'Цвет', options: NamedColor.all, label: (c) => c.name, selected: _color, leading: (c) => ColorDot(hexColor(c.hex)));
                    if (c != null) setState(() => _color = c);
                  },
                ),
              ]),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const FieldLabel('Материал'),
                SelectField(
                  value: _material,
                  placeholder: 'Выбрать',
                  onTap: () async {
                    final m = await pickFromSheet(context, title: 'Материал', options: materials, label: (m) => m, selected: _material);
                    if (m != null) setState(() => _material = m);
                  },
                ),
              ]),
            ),
          ]),
          const FieldLabel('Сезон'),
          SeasonPicker(selected: _seasons, onChanged: () => setState(() {})),
          const FieldLabel('Мои теги'),
          TagEditor(tags: _tags, onChanged: () => setState(() {})),
          const FieldLabel('Заметка'),
          AppTextField(controller: _note, hint: 'С чем носить, где купила…', maxLines: 4),
        ],
      );
}
