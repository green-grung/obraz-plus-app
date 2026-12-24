import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../data/repository.dart' show ApiException;
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/onboarding_parts.dart';
import 'add_item_screen.dart';
import 'shell.dart';

/// Шаг 5: подсказки к селфи и запуск анализа цветотипа.
class ColorTypeIntroScreen extends StatefulWidget {
  const ColorTypeIntroScreen({super.key, this.fromHome = false, this.fullLength = false});

  final bool fromHome;
  final bool fullLength;
  @override
  State<ColorTypeIntroScreen> createState() => _ColorTypeIntroScreenState();
}

class _ColorTypeIntroScreenState extends State<ColorTypeIntroScreen> {
  bool _analyzing = false;
  String? _error;

  void _openApp({bool addItem = false}) {
    final nav = Navigator.of(context);
    if (widget.fromHome) {
      nav.pop();
      return;
    }
    nav.pushAndRemoveUntil(fadeRoute(const MainShell()), (_) => false);
    if (addItem) nav.push(MaterialPageRoute(builder: (_) => const AddItemScreen()));
  }

  Future<ImageSource?> _chooseSource() => showModalBottomSheet<ImageSource>(
        context: context,
        backgroundColor: AppColors.cream,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Фото для анализа', style: AppText.base(size: 21, color: AppColors.wineText, weight: FontWeight.w500)),
              const SizedBox(height: 18),
              PrimaryButton(label: 'Сделать фото', icon: Icons.photo_camera_outlined, onTap: () => Navigator.pop(ctx, ImageSource.camera)),
              const SizedBox(height: 10),
              OutlineButton(label: 'Из галереи', icon: Icons.photo_library_outlined, onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
            ]),
          ),
        ),
      );

  Future<void> _takePhoto() async {
    final source = await _chooseSource();
    if (source == null || !mounted) return;
    setState(() {
      _analyzing = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      final file = await ImagePicker().pickImage(source: source, requestFullMetadata: false);
      if (file == null || !mounted) return;
      final task = await state.analyzeAppearance(
        PickedPhoto(await file.readAsBytes(), file.name),
        fullLength: widget.fullLength,
      );
      if (!mounted) return;
      if (task.status == TaskStatus.failed) {
        setState(() => _error = task.error ?? 'Анализ не удался. Попробуй другое фото.');
        return;
      }
      final profile = state.profile;
      if (widget.fullLength && profile?.kibbeType == null) {
        setState(() => _error = 'Тип по Кибби пока не определён. Попробуй фото в полный рост, где хорошо виден силуэт.');
        return;
      }
      if (profile?.demo == true) {
        state.showToast('Пример анализа', 'Локальный профиль с демонстрационным результатом');
      } else if (widget.fullLength) {
        state.showToast('Тип по Кибби определён', 'Цветотип сохранён');
      } else {
        state.showToast('Профиль готов', profile?.kibbeType == null
            ? 'Цветотип определён. Для типа по Кибби нужно фото в полный рост.'
            : 'Цветотип и тип по Кибби определены');
      }
      _openApp();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось прочитать фото или получить результат. Попробуй другое фото.');
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(children: [
            if (widget.fromHome)
              const ScreenHeading(title: 'Анализ внешности')
            else
              const OnboardingHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
                child: Column(children: [
                  OnboardingTitle(
                    title: widget.fullLength ? 'Определим тип по Кибби' : 'Теперь давай узнаем твой цветотип',
                    text: widget.fullLength
                        ? 'Выбери фото в полный рост при дневном свете, где хорошо виден силуэт.'
                        : 'Сделай фото при дневном свете для точного анализа лица:',
                  ),
                  if (_error case final error?) ...[
                    const SizedBox(height: 12),
                    Text(error, style: AppText.base(color: AppColors.wine)),
                  ],
                  const SizedBox(height: 26),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(32)),
                    child: widget.fullLength ? const Column(children: [
                      _Tip(icon: Icons.person_outline, accent: 'С головы до ног', text: 'оставь в кадре голову и стопы.'),
                      Divider(height: 1, thickness: 1, color: AppColors.border),
                      _Tip(icon: Icons.straighten_outlined, accent: 'Камера прямо', text: 'попроси снять с уровня талии.'),
                      Divider(height: 1, thickness: 1, color: AppColors.border),
                      _Tip(icon: Icons.checkroom_outlined, accent: 'Видимый силуэт', text: 'встань прямо в одежде, по которой видны пропорции.'),
                    ]) : const Column(children: [
                      _Tip(icon: Icons.wb_sunny_outlined, accent: 'Дневной свет', text: 'лицом к окну, без жестких теней.'),
                      Divider(height: 1, thickness: 1, color: AppColors.border),
                      _Tip(icon: Icons.visibility_off_outlined, accent: 'Без фильтров и очков', text: 'нужны естественные оттенки.'),
                      Divider(height: 1, thickness: 1, color: AppColors.border),
                      _Tip(icon: Icons.face_outlined, accent: 'Убери волосы от лица', text: 'чтобы был виден подтон кожи.'),
                    ]),
                  ),
                ]),
              ),
            ),
            OnboardingBottom(
              step: 4,
              label: _analyzing ? 'Анализируем фото…' : 'Сделать или загрузить фото',
              icon: Icons.photo_camera_outlined,
              busy: _analyzing,
              onTap: _takePhoto,
              footer: UnderlineLink(
                label: widget.fromHome ? 'Вернуться на главную' : 'Пропустить и добавить вещи',
                onTap: _analyzing ? null : () => _openApp(addItem: true),
              ),
            ),
          ]),
        ),
      );
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.accent, required this.text});
  final IconData icon;
  final String accent;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: AppColors.wine, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: accent, style: AppText.base(size: 14.5, color: AppColors.wine, weight: FontWeight.w600)),
                TextSpan(text: ' — $text', style: AppText.base(size: 14.5, color: AppColors.muted)),
              ]),
              style: const TextStyle(height: 1.45),
            ),
          ),
        ]),
      );
}
