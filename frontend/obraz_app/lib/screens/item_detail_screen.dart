import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import 'add_item_screen.dart';
import 'appearance_screens.dart' show hexColor;

/// Подписанное значение в инфо-карточке.
class InfoCell extends StatelessWidget {
  const InfoCell(this.label, this.value, {super.key, this.leading});
  final String label;
  final String value;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppText.base(size: 12, color: AppColors.muted)),
        const SizedBox(height: 7),
        Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Flexible(child: Text(value, style: AppText.base(size: 15.5, color: AppColors.ink))),
        ]),
      ]);
}

class TagRow extends StatelessWidget {
  const TagRow(this.tags, {super.key});
  final List<String> tags;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 7, runSpacing: 8, children: [
        for (final t in tags)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.circular(20)),
            child: Text(t, style: AppText.base(size: 14, color: AppColors.wine)),
          ),
      ]);
}

class NoteCard extends StatelessWidget {
  const NoteCard(this.note, {super.key});
  final String note;
  @override
  Widget build(BuildContext context) => CreamCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Заметка', style: AppText.base(size: 12, color: AppColors.muted)),
          const SizedBox(height: 6),
          Text(note, style: AppText.base(size: 15, color: AppColors.ink)),
        ]),
      );
}

/// Ряд кнопок «Удалить / Редактировать фото / Редактировать описание».
class DetailActions extends StatelessWidget {
  const DetailActions({super.key, required this.onDelete, required this.onEditPhoto, required this.onEditInfo});
  final VoidCallback onDelete;
  final VoidCallback onEditPhoto;
  final VoidCallback onEditInfo;
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: TileButton(icon: Icons.delete_outline, label: 'Удалить', color: AppColors.cream, bordered: true, onTap: onDelete)),
        const SizedBox(width: 8),
        Expanded(child: TileButton(icon: Icons.image_outlined, label: 'Редактировать\nфото', onTap: onEditPhoto)),
        const SizedBox(width: 8),
        Expanded(child: TileButton(icon: Icons.edit_outlined, label: 'Редактировать\nописание', onTap: onEditInfo)),
      ]);
}

class ItemDetailScreen extends StatelessWidget {
  const ItemDetailScreen({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final item = state.itemById(itemId);
    if (item == null) return const Scaffold(backgroundColor: AppColors.bg);

    void edit(int step) => Navigator.push(context, MaterialPageRoute(builder: (_) => AddItemScreen(existing: item, initialStep: step)));

    Future<void> delete() async {
      final ok = await confirmSheet(context,
          title: 'Удалить вещь?', text: '«${item.name}» исчезнет из гардероба.\nВосстановить вещь не получится.');
      if (!ok || !context.mounted) return;
      Navigator.pop(context);
      await state.deleteClothing(item.id);
      state.showToast('Вещь удалена', item.name);
    }

    final subtitle = [item.category.label, if (item.kind != null) item.kind!].join(' / ');
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          PillHeader(title: 'Карточка вещи', dark: true, arrowBack: true, onBack: () => Navigator.pop(context)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              children: [
                Container(
                  height: 295,
                  decoration: BoxDecoration(color: AppColors.pinkSoft, borderRadius: BorderRadius.circular(30)),
                  child: Stack(alignment: Alignment.center, children: [
                    Container(width: 233, height: 225, margin: const EdgeInsets.only(top: 10), decoration: const BoxDecoration(color: AppColors.pinkCircle, shape: BoxShape.circle)),
                    Padding(padding: const EdgeInsets.fromLTRB(60, 22, 60, 46), child: AppImage(item.imageUrl)),
                    const Positioned(left: 14, top: 13, child: CheckBadge('В гардеробе')),
                  ]),
                ),
                const SizedBox(height: 20),
                Text(item.name, style: AppText.base(size: 26, color: AppColors.text, weight: FontWeight.w500)),
                const SizedBox(height: 8),
                Text(subtitle, style: AppText.base(size: 13.5, color: AppColors.muted)),
                const SizedBox(height: 14),
                CreamCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(15, 15, 15, 15),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: InfoCell('Цвет', item.colorName ?? '—',
                            leading: item.colorHex != null ? ColorDot(hexColor(item.colorHex!), size: 12) : null),
                      ),
                      Expanded(child: InfoCell('Материал', item.material ?? '—')),
                    ]),
                    const SizedBox(height: 14),
                    InfoCell('Сезон', item.seasons.isEmpty ? 'Всесезонная' : Season.joinLabels(item.seasons)),
                  ]),
                ),
                if (item.styleTags.isNotEmpty) ...[const SizedBox(height: 12), TagRow(item.styleTags)],
                if (item.note != null) ...[const SizedBox(height: 12), NoteCard(item.note!)],
                const SizedBox(height: 16),
                Center(child: Text('Добавлено ${formatDate(item.createdAt)}', style: AppText.base(size: 12, color: AppColors.muted))),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: DetailActions(onDelete: delete, onEditPhoto: () => edit(0), onEditInfo: () => edit(1)),
          ),
        ]),
      ),
    );
  }
}
