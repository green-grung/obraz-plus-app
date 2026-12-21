import 'package:material_ui/material_ui.dart';

import '../data/local_images.dart';
import '../theme.dart';
import 'shapes.dart';

/// Картинка по image_url: `asset://`, `mem://` (mock) или http(s).
class AppImage extends StatelessWidget {
  const AppImage(this.url, {super.key, this.fit = BoxFit.contain, this.width, this.height, this.preview = false});
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    Widget fallback(BuildContext _, Object _, StackTrace? _) =>
        SizedBox(width: width, height: height, child: const Icon(Icons.image_outlined, color: AppColors.rose));
    if (url.startsWith('asset://')) {
      return Image.asset(url.substring(8), fit: fit, width: width, height: height, errorBuilder: fallback);
    }
    if (url.startsWith('mem://')) {
      final bytes = LocalImages.get(url);
      if (bytes == null) return fallback(context, 'missing', null);
      return Image.memory(bytes, fit: fit, width: width, height: height, errorBuilder: fallback);
    }
    if (url.isEmpty) return fallback(context, 'empty', null);
    final src = preview && url.startsWith('/media/') ? '$url?preview=true' : url;
    return Image.network(src, fit: fit, width: width, height: height, errorBuilder: fallback,
      frameBuilder: (context, child, frame, synchronous) {
        if (synchronous || frame != null) return child;
        return const Center(child: SizedBox.square(
          dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.rose),
        ));
      },
    );
  }
}

/// Шапка-пилюля: «Настройки», «‹ Личные данные», «← В гардероб».
class PillHeader extends StatelessWidget {
  const PillHeader({
    super.key,
    required this.title,
    this.onBack,
    this.dark = false,
    this.arrowBack = false,
  });

  final String title;
  final VoidCallback? onBack;

  /// true — розовая (rose) шапка с бордовым текстом как в «В гардероб».
  final bool dark;
  final bool arrowBack;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? AppColors.rose : AppColors.pink;
    final fg = dark ? AppColors.wineText : (onBack != null ? AppColors.wineBright : AppColors.rose);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onBack,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 20),
                if (onBack != null) ...[
                  arrowBack
                      ? Icon(Icons.arrow_back, color: fg, size: 20)
                      : Padding(padding: const EdgeInsets.only(left: 2), child: Chevron(color: fg, size: 13, left: true)),
                  SizedBox(width: arrowBack ? 22 : 24),
                ],
                Expanded(
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.base(size: 22, weight: FontWeight.w500, color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Круглая кнопка «назад» (ИИ-стилист).
class ScreenHeading extends StatelessWidget {
  const ScreenHeading({super.key, required this.title, this.subtitle, this.onBack, this.showBack = true});

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final bool showBack;

  @override
  Widget build(BuildContext context) => Row(children: [
        if (showBack) ...[RoundBackButton(onTap: onBack), const SizedBox(width: 14)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.base(size: 16, color: AppColors.wineText, weight: FontWeight.w700)),
            if (subtitle != null)
              Text(subtitle!, style: AppText.base(size: 14, color: AppColors.wineText)),
          ]),
        ),
      ]);
}

class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key, this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.rose,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap ?? () => Navigator.of(context).maybePop(),
          child: const SizedBox.square(
            dimension: 50,
            child: Icon(Icons.arrow_back, color: AppColors.wineText, size: 20),
          ),
        ),
      );
}

class CreamCard extends StatelessWidget {
  const CreamCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color = AppColors.cream, this.radius = 26, this.border = false});
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;
  final bool border;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          border: border ? Border.all(color: AppColors.border) : null,
        ),
        child: child,
      );
}

/// Строка списка «Заголовок / подзаголовок ›».
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.title, this.subtitle, this.value, this.trailing, this.onTap, this.titleStyle});
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: titleStyle ?? AppText.base(size: 15, color: AppColors.ink)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(subtitle!, style: AppText.base(size: 13, color: AppColors.muted)),
                    ],
                  ],
                ),
              ),
              if (value != null) Padding(padding: const EdgeInsets.only(right: 56), child: Text(value!, style: AppText.base(size: 13, color: AppColors.muted))),
              trailing ?? const Chevron(),
              const SizedBox(width: 10),
            ],
          ),
        ),
      );
}

class RowDivider extends StatelessWidget {
  const RowDivider({super.key});
  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: AppColors.line, indent: 18, endIndent: 18);
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.top = 22, this.bottom = 10, this.size = 15});
  final String text;
  final double top;
  final double bottom;
  final double size;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(0, top, 0, bottom),
        child: Text(text, style: AppText.base(size: size, color: AppColors.muted)),
      );
}

/// Большая кнопка-пилюля.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.onTap, this.icon, this.color = AppColors.wine, this.textColor = AppColors.cream, this.height = 48, this.busy = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;
  final Color textColor;
  final double height;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    final bg = enabled || busy ? color : AppColors.disabled;
    final fg = enabled || busy ? textColor : AppColors.muted;
    return Material(
      color: bg,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Center(
            child: busy
                ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null && enabled) ...[Icon(icon, color: fg, size: 20), const SizedBox(width: 14)],
                      Text(label, style: AppText.base(size: 16, color: fg, weight: FontWeight.w500)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Кнопка с обводкой («Из галереи», «Отмена», «Отменить подбор»).
class OutlineButton extends StatelessWidget {
  const OutlineButton({super.key, required this.label, this.onTap, this.icon, this.height = 48, this.color = AppColors.cream, this.textColor = AppColors.wine});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: const StadiumBorder(side: BorderSide(color: AppColors.border, width: 1.2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 19, color: textColor), const SizedBox(width: 12)],
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.base(size: 15, color: textColor))),
              ],
            ),
          ),
        ),
      );
}

/// Розовая квадратная кнопка «иконка + подпись» (Обрезать / Повернуть / …).
class TileButton extends StatelessWidget {
  const TileButton({super.key, required this.icon, required this.label, this.onTap, this.color = AppColors.pink, this.bordered = false, this.height = 60});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final bool bordered;
  final double height;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: bordered ? const BorderSide(color: AppColors.border, width: 1.2) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: AppColors.wine),
                const SizedBox(height: 5),
                Text(label, textAlign: TextAlign.center, style: AppText.base(size: 11.5, color: AppColors.wine, height: 1.25)),
              ],
            ),
          ),
        ),
      );
}

enum PillStyle {
  /// розовая заливка + rose-обводка (ИИ-стилист)
  outlined,

  /// розовая заливка без обводки (сезоны, теги)
  soft,
}

/// Чип выбора.
class SelectPill extends StatelessWidget {
  const SelectPill({super.key, required this.label, required this.selected, this.onTap, this.style = PillStyle.soft, this.size = 14, this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7)});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final PillStyle style;
  final double size;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final outlined = style == PillStyle.outlined;
    final fg = selected ? (outlined ? AppColors.rose : AppColors.wine) : (outlined ? AppColors.text : AppColors.muted);
    final side = selected
        ? (outlined ? const BorderSide(color: AppColors.rose, width: 1.2) : const BorderSide(color: AppColors.pink, width: 1.2))
        : const BorderSide(color: AppColors.border, width: 1.2);
    return Material(
      color: selected ? AppColors.pink : AppColors.cream,
      shape: StadiumBorder(side: side),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: Text(label, style: AppText.base(size: size, color: fg))),
      ),
    );
  }
}

/// Переключатель шагов «1 - Фото | 2 - Описание».
class StepTabs extends StatelessWidget {
  const StepTabs({super.key, required this.step, this.onStep});
  final int step;
  final ValueChanged<int>? onStep;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, String label) => Expanded(
          child: GestureDetector(
            onTap: onStep == null ? null : () => onStep!(i),
            child: Container(
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: step == i ? AppColors.pink : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(label,
                  style: AppText.base(size: 11.5, color: step == i ? AppColors.wineText : AppColors.muted)),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 9, 20, 0),
      child: Row(children: [tab(0, '1 - Фото'), const SizedBox(width: 6), tab(1, '2 - Описание')]),
    );
  }
}

class AppSpinner extends StatelessWidget {
  const AppSpinner({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: const CircularProgressIndicator(
          strokeWidth: 2.4,
          color: AppColors.wine,
          backgroundColor: Color(0xFFEBC9D0),
          strokeCap: StrokeCap.round,
        ),
      );
}

/// Карточка состояния поверх фото: загрузка / ошибка.
class StatusCard extends StatelessWidget {
  const StatusCard({super.key, required this.title, required this.subtitle, this.error = false, this.leading});
  final String title;
  final String subtitle;
  final bool error;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
        decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[leading!, const SizedBox(height: 14)],
            error
                ? Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
                    child: Text('!', style: AppText.base(size: 18, color: AppColors.wine, weight: FontWeight.w700)),
                  )
                : const AppSpinner(),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: AppText.base(size: 19, color: AppColors.wineText, weight: FontWeight.w500)),
            const SizedBox(height: 10),
            Text(subtitle, textAlign: TextAlign.center, style: AppText.base(size: 13.5, color: AppColors.muted, height: 1.4)),
          ],
        ),
      );
}

/// Бейдж «✓ В гардеробе» / «✓ Фон удалён автоматически».
class CheckBadge extends StatelessWidget {
  const CheckBadge(this.label, {super.key, this.color = AppColors.cream});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.check, size: 13, color: AppColors.wine),
          const SizedBox(width: 8),
          Text(label, style: AppText.base(size: 11.5, color: AppColors.wine)),
        ]),
      );
}

/// Круглая отметка выбора на плитке вещи.
class SelectMark extends StatelessWidget {
  const SelectMark({super.key, this.size = 32, this.light = false});
  final double size;
  final bool light;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: light ? Colors.white.withValues(alpha: 0.6) : AppColors.pink.withValues(alpha: 0.7),
          border: Border.all(color: light ? AppColors.pink : AppColors.rose, width: 2),
        ),
        child: Icon(Icons.check, size: size * 0.62, color: light ? AppColors.pink : AppColors.rose),
      );
}

/// Плитка вещи (белая, скруглённая).
class ItemTile extends StatelessWidget {
  const ItemTile({super.key, required this.imageUrl, this.onTap, this.selected = false, this.radius = 14});
  final String imageUrl;
  final VoidCallback? onTap;
  final bool selected;
  final double radius;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(padding: const EdgeInsets.all(6), child: AppImage(imageUrl, preview: true)),
              if (selected) const Positioned(top: 6, right: 6, child: SelectMark()),
            ],
          ),
        ),
      );
}

String plural(int n, String one, String few, String many) {
  final m10 = n % 10, m100 = n % 100;
  if (m10 == 1 && m100 != 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}

String formatDate(DateTime? d) {
  if (d == null) return '';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

/// Нижняя шторка подтверждения («Удалить вещь?»).
Future<bool> confirmSheet(BuildContext context,
    {required String title, required String text, String confirm = 'Удалить', String cancel = 'Отмена'}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    backgroundColor: AppColors.cream,
    barrierColor: const Color(0x88524444),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.base(size: 23, color: AppColors.wineText, weight: FontWeight.w500)),
          const SizedBox(height: 14),
          Text(text, style: AppText.base(size: 14, color: AppColors.muted, height: 1.45)),
          const SizedBox(height: 22),
          Row(children: [
            Expanded(child: OutlineButton(label: cancel, onTap: () => Navigator.pop(ctx, false))),
            const SizedBox(width: 10),
            Expanded(child: PrimaryButton(label: confirm, onTap: () => Navigator.pop(ctx, true))),
          ]),
        ],
      ),
    ),
  );
  return r ?? false;
}

/// Шторка выбора из списка.
Future<T?> pickFromSheet<T>(BuildContext context,
    {required String title, required List<T> options, required String Function(T) label, T? selected, Widget Function(T)? leading}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 8),
            child: Text(title, style: AppText.base(size: 20, color: AppColors.wineText, weight: FontWeight.w500)),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 20),
              children: [
                for (final o in options)
                  InkWell(
                    onTap: () => Navigator.pop(ctx, o),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                      child: Row(children: [
                        if (leading != null) ...[leading(o), const SizedBox(width: 12)],
                        Expanded(child: Text(label(o), style: AppText.base(size: 15, color: AppColors.ink))),
                        if (o == selected) const Icon(Icons.check, size: 18, color: AppColors.rose),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Диалог ввода текста.
Future<String?> promptText(BuildContext context, {required String title, String? initial, String hint = '', int maxLines = 1}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: Text(title, style: AppText.base(size: 19, color: AppColors.wineText, weight: FontWeight.w500)),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLines: maxLines,
        style: AppText.base(size: 15, color: AppColors.ink),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppText.base(size: 15, color: AppColors.muted),
          enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.border)),
          focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.rose)),
        ),
        onSubmitted: maxLines == 1 ? (v) => Navigator.pop(ctx, v) : null,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Отмена', style: AppText.base(color: AppColors.muted))),
        TextButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text('Готово', style: AppText.base(color: AppColors.wine, weight: FontWeight.w700))),
      ],
    ),
  );
}

void showSoon(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.wine,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      content: Text('$what — скоро', style: AppText.base(color: AppColors.cream)),
    ));
}
