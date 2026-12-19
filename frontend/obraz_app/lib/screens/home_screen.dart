import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../data/style_catalog.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
import '../widgets/outfit_visual.dart';
import '../widgets/shapes.dart';
import 'appearance_screens.dart';
import 'outfit_detail_screen.dart';
import 'stylist_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenWardrobe});
  final VoidCallback? onOpenWardrobe;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _analyzing = false;
  String? _analysisError;
  String? _outfitSelectionKey;
  List<Outfit> _featured = [];

  List<Outfit> _featuredOutfits(List<Outfit> outfits) {
    final recent = outfits
        .where((outfit) => (outfit.generated || (outfit.review?.score ?? 0) >= 4) &&
            (outfit.items.isNotEmpty || outfit.imageUrl != null))
        .toList()
      ..sort((a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
          .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0));
    final candidates = recent.take(10).toList();
    final key = candidates.map((outfit) => outfit.id).join('|');
    if (_outfitSelectionKey != key) {
      _outfitSelectionKey = key;
      _featured = (candidates..shuffle()).take(6).toList();
    }
    return [for (final selected in _featured) recent.firstWhere((outfit) => outfit.id == selected.id)];
  }

  void _push(Widget page) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => page));

  Future<void> _analyze() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
    if (file == null || !mounted) return;
    setState(() {
      _analyzing = true;
      _analysisError = null;
    });
    final state = context.read<AppState>();
    try {
      final task = await state
          .analyzeAppearance(PickedPhoto(await file.readAsBytes(), file.name))
          .timeout(const Duration(minutes: 2));
      if (!mounted) return;
      if (task.status == TaskStatus.completed) {
        if (state.profile?.demo == true) {
          state.showToast('Профиль сохранён', 'Цветотип и тип по Кибби доступны в профиле');
        } else {
          state.showToast('Профиль готов', 'Цветотип и тип по Кибби определены');
        }
      } else {
        _analysisError = task.error ?? 'Анализ не удался';
      }
    } catch (_) {
      _analysisError = 'Не удалось получить результат';
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    final profile = state.profile;
    final color = colorTypeInfo(profile);
    final kibbe = kibbeTypeInfo(profile);
    final featured = _featuredOutfits(state.outfits);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, kNavHeight + 20),
        children: [
          const ScreenHeading(title: 'Главная', showBack: false),
          const SizedBox(height: 14),
          Row(children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
              clipBehavior: Clip.antiAlias,
              child: user?.avatarUrl != null ? AppImage(user!.avatarUrl!, fit: BoxFit.cover) : const ProfileGlyph(color: AppColors.rose),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Привет ${user?.name ?? ''},\n', style: AppText.base(size: 14.5, color: AppColors.wineBright, weight: FontWeight.w600)),
                  TextSpan(text: 'готова собрать новый образ?', style: AppText.base(size: 14.5, color: AppColors.muted)),
                ]),
                style: const TextStyle(height: 1.4),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          _StylistCard(onTap: () => _push(const StylistFormScreen())),
          const SizedBox(height: 22),
          Text('Твои наряды', style: AppText.base(size: 28, color: AppColors.ink, weight: FontWeight.w500)),
          const SizedBox(height: 10),
          if (featured.isEmpty)
            Text('Здесь появятся наряды стилиста и твои образы с высокой оценкой.',
                style: AppText.base(color: AppColors.muted))
          else
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: featured.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final outfit = featured[index];
                  return Material(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _push(OutfitDetailScreen(outfitId: outfit.id)),
                      child: SizedBox(
                        width: 143,
                        child: Stack(fit: StackFit.expand, children: [
                          if (outfit.imageUrl case final photo?)
                            AppImage(photo, fit: BoxFit.cover)
                          else
                            Center(child: OutfitVisual(outfit: outfit, height: 164)),
                          if (outfit.createdAt case final date?)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: DecoratedBox(
                                decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(8)),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  child: Text(formatDate(date).substring(0, 5),
                                      style: AppText.base(size: 10, color: AppColors.wine)),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 18),
          Text('Твои параметры', style: AppText.base(size: 31, color: AppColors.ink, weight: FontWeight.w500)),
          const SizedBox(height: 18),
          SizedBox(
            height: 268,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 175,
                  child: _ParamCard(
                    color: AppColors.wine,
                    label: 'Цветотип',
                    title: color?.shortTitle ?? (_analyzing ? 'анализируем…' : 'не определён'),
                    titleSize: 26,
                    footer: profile != null
                        ? 'описание / палитра / советы'
                        : !AppConfig.appearanceAnalysisEnabled
                            ? 'анализ недоступен в этой версии'
                            : _analysisError ?? 'загрузи фото — ИИ определит',
                    onTap: profile == null
                        ? (_analyzing || !AppConfig.appearanceAnalysisEnabled ? null : _analyze)
                        : () => _push(ColorTypeScreen(profile: profile)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 155,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _ParamCard(
                          color: AppColors.rose,
                          label: 'Тип по Кибби',
                          title: kibbe?.shortTitle ?? 'Не определён',
                          titleSize: 21,
                          footer: 'правила / черты',
                          onTap: profile?.kibbeType == null ? null : () => _push(KibbeScreen(profile: profile!)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Material(
                        color: AppColors.pink,
                        borderRadius: BorderRadius.circular(28),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => showSoon(context, 'Тип фигуры по меркам'),
                          child: SizedBox(
                            height: 58,
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Flower(size: 32, fill: null, stroke: AppColors.rose, strokeWidth: 1.6),
                              const SizedBox(width: 12),
                              Text('Тип фигуры', style: AppText.base(size: 15, color: AppColors.rose)),
                            ]),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Список желаемого',
            icon: Icons.add,
            onTap: () => showSoon(context, 'Список желаемого'),
          ),
        ],
      ),
    );
  }
}

class _StylistCard extends StatelessWidget {
  const _StylistCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.pink,
        borderRadius: BorderRadius.circular(32),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 157,
            child: Stack(
              children: [
                // декоративные «лепестки» на фоне
                const Positioned(right: -70, top: -150, child: Flower(size: 330, fill: AppColors.pinkBlob)),
                Positioned(left: -120, bottom: -230, child: Opacity(opacity: 0.55, child: const Flower(size: 300, fill: AppColors.pinkBlob))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 22, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ИИ-стилист', style: AppText.base(size: 14.5, color: AppColors.wineBright, weight: FontWeight.w500)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: Text('Найти наряд', style: AppText.base(size: 29, color: AppColors.ink, weight: FontWeight.w500))),
                        const Chevron(color: AppColors.wineBright, size: 20),
                      ]),
                      const SizedBox(height: 10),
                      Text(
                        'Напиши своему персональному стилисту, чтобы создать неотразимый образ специально под тебя и твой случай.',
                        style: AppText.base(size: 12.5, color: AppColors.muted, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ParamCard extends StatelessWidget {
  const _ParamCard({required this.color, required this.label, required this.title, required this.footer, required this.titleSize, this.onTap});
  final Color color;
  final String label;
  final String title;
  final String footer;
  final double titleSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 16, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppText.base(size: 13, color: AppColors.cream)),
                const SizedBox(height: 8),
                Text(title, style: AppText.base(size: titleSize, color: AppColors.cream, weight: FontWeight.w500, height: 1.1)),
                const Spacer(),
                Text(footer, style: AppText.base(size: 11.5, color: AppColors.cream, height: 1.15)),
              ],
            ),
          ),
        ),
      );
}
