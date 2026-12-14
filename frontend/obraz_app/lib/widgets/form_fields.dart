import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';
import 'common.dart';

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(text, style: AppText.base(size: 13, color: AppColors.muted)),
      );
}

InputDecoration _decoration(String hint) {
  OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: c, width: 1.2));
  return InputDecoration(
    hintText: hint,
    hintStyle: AppText.base(size: 15, color: AppColors.muted),
    filled: true,
    fillColor: AppColors.cream,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    enabledBorder: b(AppColors.border),
    focusedBorder: b(AppColors.rose),
    border: b(AppColors.border),
  );
}

class AppTextField extends StatelessWidget {
  const AppTextField({super.key, required this.controller, this.hint = '', this.maxLines = 1});
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        minLines: maxLines,
        maxLines: maxLines,
        style: AppText.base(size: 15, color: AppColors.ink),
        decoration: _decoration(hint),
      );
}

/// Поле-«селект» с галочкой вниз; открывает шторку выбора.
class SelectField extends StatelessWidget {
  const SelectField({super.key, required this.value, required this.onTap, this.placeholder = '', this.leading});
  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: AppColors.border, width: 1.2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 49,
            child: Row(children: [
              const SizedBox(width: 14),
              if (leading != null) ...[leading!, const SizedBox(width: 10)],
              Expanded(
                child: Text(value ?? placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.base(size: 15, color: value == null ? AppColors.muted : AppColors.ink)),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.wine, size: 20),
              const SizedBox(width: 18),
            ]),
          ),
        ),
      );
}

class ColorDot extends StatelessWidget {
  const ColorDot(this.color, {super.key, this.size = 13});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
      );
}

class SeasonPicker extends StatelessWidget {
  const SeasonPicker({super.key, required this.selected, required this.onChanged});
  final Set<Season> selected;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 7, runSpacing: 8, children: [
        for (final s in Season.values)
          SelectPill(
            label: s.label,
            selected: selected.contains(s),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            onTap: () {
              selected.contains(s) ? selected.remove(s) : selected.add(s);
              onChanged();
            },
          ),
      ]);
}

/// Теги: розовые пилюли (тап — удалить) и «+ Тег».
class TagEditor extends StatelessWidget {
  const TagEditor({super.key, required this.tags, required this.onChanged});
  final List<String> tags;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 7, runSpacing: 8, children: [
        for (final t in tags)
          Tooltip(
            message: 'Нажми, чтобы убрать',
            child: SelectPill(
              label: t,
              selected: true,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              onTap: () {
                tags.remove(t);
                onChanged();
              },
            ),
          ),
        Material(
          color: AppColors.cream,
          shape: const StadiumBorder(side: BorderSide(color: AppColors.border, width: 1.2)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              final t = await promptText(context, title: 'Новый тег', hint: 'Например, «Офис»');
              if (t != null && t.trim().isNotEmpty && !tags.contains(t.trim())) {
                tags.add(t.trim());
                onChanged();
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.add, size: 15, color: AppColors.wine),
                const SizedBox(width: 6),
                Text('Тег', style: AppText.base(size: 14, color: AppColors.wine)),
              ]),
            ),
          ),
        ),
      ]);
}
