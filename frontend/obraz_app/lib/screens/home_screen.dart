import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/style_catalog.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
import '../widgets/outfit_visual.dart';
import '../widgets/shapes.dart';
import 'appearance_screens.dart';
import 'color_type_intro_screen.dart';
import 'outfit_detail_screen.dart';
import 'stylist_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenWardrobe});
  final VoidCallback? onOpenWardrobe;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _outfitSelectionKey;
  List<Outfit> _featured = [];

  List<Outfit> _featuredOutfits(List<Outfit> outfits) {
    final recent = outfits
        .where((outfit) => outfit.items.isNotEmpty || outfit.imageUrl != null)
        .toList()
      ..sort((a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
          .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0));
    final favorites = recent.where((outfit) => outfit.favorite);
    final candidates = recent
        .where((outfit) => !outfit.favorite && (outfit.generated || (outfit.review?.score ?? 0) >= 4))
        .take(10)
        .toList();
    final key = candidates.map((outfit) => outfit.id).join('|');
    if (_outfitSelectionKey != key) {
      _outfitSelectionKey = key;
      _featured = (candidates..shuffle()).take(6).toList();
    }
    final byId = {for (final outfit in recent) outfit.id: outfit};
    return [...favorites, for (final selected in _featured) byId[selected.id]!];
  }

  void _push(Widget page) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => page));

  void _analyze({bool fullLength = false}) =>
      _push(ColorTypeIntroScreen(fromHome: true, fullLength: fullLength));

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    final profile = state.profile;
    final color = colorTypeInfo(profile);
    final kibbe = kibbeTypeInfo(profile);
    final featured = _featuredOutfits(state.outfits);
    final firstVisit = profile == null && state.items.isEmpty && state.outfits.isEmpty;
    final sectionTitle = AppText.base(size: 28, color: AppColors.ink, weight: FontWeight.w500);
    const analyzeLabel = 'Загрузить фото для анализа';

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, kNavHeight + 20),
        children: [
          Row(children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
              clipBehavior: Clip.antiAlias,
              child: user?.avatarUrl != null ? AppImage(user!.avatarUrl!, fit: BoxFit.cover) : const Center(child: ProfileGlyph(size: 42, color: AppColors.rose)),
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
          if (!firstVisit) ...[
          Text('Твои наряды', style: sectionTitle),
          const SizedBox(height: 10),
          if (featured.isEmpty)
            Text('Здесь будут отображаться твои самые удачные наряды',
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
          ],
          Text('Твои параметры', style: sectionTitle),
          const SizedBox(height: 18),
          if (firstVisit)
            _StylistCard(
              title: 'Определить сейчас!',
              description: 'Узнай свой цветотип и тип по Кибби, чтобы учитывать их при подборе образов.',
              appearance: true,
              onTap: _analyze,
            )
          else ...[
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
                    title: color?.shortTitle ?? 'Нет данных',
                    titleSize: color == null ? 21 : 25,
                    footer: color != null ? 'Описание / палитра / советы' : analyzeLabel,
                    onTap: profile == null || color == null
                        ? _analyze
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
                          title: kibbe?.shortTitle ?? 'Нет данных',
                          titleSize: 21,
                          footer: kibbe != null ? 'Правила / черты' : analyzeLabel,
                          onTap: kibbe == null ? () => _analyze(fullLength: true) : () => _push(KibbeScreen(profile: profile!)),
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
                              const Icon(Icons.add, size: 25, color: AppColors.rose),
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
        ],
      ),
    );
  }
}

class _StylistCard extends StatelessWidget {
  const _StylistCard({
    required this.onTap,
    this.title = 'Найти наряд',
    this.description = 'ИИ-стилист подберёт сочетания из гардероба под погоду и твои планы.',
    this.appearance = false,
  });
  final VoidCallback onTap;
  final String title;
  final String description;
  final bool appearance;

  @override
  Widget build(BuildContext context) => Material(
        color: appearance ? AppColors.wine : AppColors.pink,
        borderRadius: BorderRadius.circular(32),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 173),
            child: Stack(
              children: [
                // декоративные «лепестки» на фоне
                Positioned(right: -70, top: -150, child: Opacity(opacity: appearance ? 0.13 : 1, child: const Flower(size: 330, fill: AppColors.pinkBlob))),
                Positioned(left: -120, bottom: -230, child: Opacity(opacity: appearance ? 0.13 : 0.55, child: const Flower(size: 300, fill: AppColors.pinkBlob))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 23, 22, 23),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!appearance) ...[
                      Text('ИИ-стилист', style: AppText.base(size: 14.5, color: AppColors.wineBright, weight: FontWeight.w500)),
                      const SizedBox(height: 10),
                      ],
                      Row(children: [
                        Expanded(child: Text(title, style: AppText.base(size: 29, color: appearance ? AppColors.cream : AppColors.ink, weight: FontWeight.w500))),
                        Chevron(color: appearance ? AppColors.cream : AppColors.wineBright, size: 20),
                      ]),
                      const SizedBox(height: 10),
                      Text(
                        description,
                        style: AppText.base(size: 13, color: appearance ? AppColors.cream : AppColors.muted, height: 1.45),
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
                Semantics(
                  label: title,
                  excludeSemantics: true,
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 2,
                    children: [
                      for (final word in title.split(RegExp(r'\s+')))
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(word, maxLines: 1, softWrap: false,
                            style: AppText.base(size: titleSize, color: AppColors.cream, weight: FontWeight.w500, height: 1.1)),
                        ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(footer, style: AppText.base(size: 11.5, color: AppColors.cream, height: 1.15)),
              ],
            ),
          ),
        ),
      );
}
