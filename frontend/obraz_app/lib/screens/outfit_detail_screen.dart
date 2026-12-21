import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/outfit_visual.dart';
import 'add_outfit_screen.dart';
import 'item_detail_screen.dart';

class OutfitDetailScreen extends StatelessWidget {
  const OutfitDetailScreen({super.key, required this.outfitId});
  final String outfitId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final o = state.outfitById(outfitId);
    if (o == null) return const Scaffold(backgroundColor: AppColors.bg);

    void edit(int step) => Navigator.push(context, MaterialPageRoute(builder: (_) => AddOutfitScreen(existing: o, initialStep: step)));

    Future<void> delete() async {
      final ok = await confirmSheet(context, title: 'Удалить наряд?', text: '«${o.name}» исчезнет из нарядов.\nВещи останутся в гардеробе.');
      if (!ok || !context.mounted) return;
      Navigator.pop(context);
      await state.deleteOutfit(o.id);
      state.showToast('Наряд удалён', o.name);
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          PillHeader(title: 'Карточка наряда', dark: true, arrowBack: true, onBack: () => Navigator.pop(context)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              children: [
                Container(
                  height: 380,
                  decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(30)),
                  child: Stack(children: [
                    Positioned(
                      left: 60,
                      right: 70,
                      top: 10,
                      bottom: 10,
                      child: Center(child: LayoutBuilder(builder: (_, c) {
                        final height = (c.maxWidth / OutfitCollage.aspectRatio).clamp(0.0, c.maxHeight).toDouble();
                        return OutfitVisual(outfit: o, height: o.imageUrl == null ? height : c.maxHeight);
                      })),
                    ),
                    Positioned(left: 14, top: 13, child: CheckBadge(o.generated ? 'Подобрал ИИ' : 'В гардеробе', color: AppColors.pink)),
                    Positioned(
                      right: 13,
                      top: 13,
                      bottom: 13,
                      child: SingleChildScrollView(
                        child: Column(children: [
                          for (final it in o.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: GestureDetector(
                                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ItemDetailScreen(itemId: it.id))),
                                child: SizedBox(
                                  width: 80,
                                  height: 72,
                                  child: Stack(clipBehavior: Clip.none, children: [
                                    Container(
                                      width: 71,
                                      height: 71,
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: AppColors.pink, width: 2),
                                      ),
                                      child: AppImage(it.imageUrl),
                                    ),
                                    const Positioned(right: -2, top: -4, child: SelectMark(size: 31, light: true)),
                                  ]),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ]),
                ),
                if (o.items.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlineButton(
                    label: 'Расположить вещи',
                    icon: Icons.open_with,
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => AddOutfitScreen(existing: o, layoutOnly: true),
                    )),
                  ),
                ],
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: Text(o.name, style: AppText.base(size: 26, color: AppColors.text, weight: FontWeight.w500))),
                  IconButton(
                    tooltip: o.favorite ? 'Убрать из любимых' : 'В любимые',
                    onPressed: () => state.toggleFavorite(o),
                    icon: Icon(o.favorite ? Icons.favorite : Icons.favorite_border, color: AppColors.rose),
                  ),
                ]),
                const SizedBox(height: 14),
                CreamCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(15, 15, 15, 15),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    InfoCell('Категория', o.occasion?.label ?? '—'),
                    const SizedBox(height: 14),
                    InfoCell('Сезон', o.seasons.isEmpty ? 'Всесезонный' : Season.joinLabels(o.seasons)),
                  ]),
                ),
                if (o.displayTags.isNotEmpty) ...[const SizedBox(height: 12), TagRow(o.displayTags)],
                if (o.explanation != null) ...[
                  const SizedBox(height: 12),
                  CreamCard(
                    color: AppColors.pink,
                    radius: 22,
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Почему это работает', style: AppText.base(size: 12, color: AppColors.wine)),
                      const SizedBox(height: 6),
                      Text(o.explanation!, style: AppText.base(size: 14, color: AppColors.ink, height: 1.4)),
                    ]),
                  ),
                ],
                if (o.note != null) ...[const SizedBox(height: 12), NoteCard(o.note!)],
                if (o.review case final review?) ...[
                  const SizedBox(height: 12),
                  CreamCard(
                    radius: 22,
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${review.source == 'rules' ? 'Оценка по правилам' : 'Оценка ИИ-стилиста'} — ${review.score.toStringAsFixed(1).replaceAll('.', ',')}/5',
                        style: AppText.base(size: 12, color: AppColors.wine),
                      ),
                      const SizedBox(height: 6),
                      Text(review.strength, style: AppText.base(height: 1.4)),
                      const SizedBox(height: 4),
                      Text(review.improvement, style: AppText.base(height: 1.4)),
                    ]),
                  ),
                ],
                const SizedBox(height: 16),
                Center(child: Text('Добавлено ${formatDate(o.createdAt)}', style: AppText.base(size: 12, color: AppColors.muted))),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: DetailActions(onDelete: delete, onEditPhoto: () => edit(0), onEditInfo: () => edit(2)),
          ),
        ]),
      ),
    );
  }
}
