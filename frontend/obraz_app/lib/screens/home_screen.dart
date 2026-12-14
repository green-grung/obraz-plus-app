import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/style_catalog.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/common.dart';
import '../widgets/shapes.dart';
import 'appearance_screens.dart';
import 'stylist_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenWardrobe});
  final VoidCallback? onOpenWardrobe;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _analyzing = false;

  void _push(Widget page) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => page));

  Future<void> _analyze() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
    if (file == null || !mounted) return;
    setState(() => _analyzing = true);
    final state = context.read<AppState>();
    final task = await state.analyzeAppearance(PickedPhoto(await file.readAsBytes(), file.name));
    if (!mounted) return;
    setState(() => _analyzing = false);
    if (task.status == TaskStatus.failed) {
      showSoon(context, task.error ?? 'Анализ не удался');
    } else {
      state.showToast('Профиль готов', 'Цветотип и тип по Кибби определены');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    final profile = state.profile;
    final color = colorTypes[profile?.colorType];
    final kibbe = kibbeTypes[profile?.kibbeType];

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
                    footer: profile == null ? 'загрузи фото — ИИ определит' : 'описание / палитра / советы',
                    onTap: profile == null
                        ? (_analyzing ? null : _analyze)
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
                          title: kibbe?.shortTitle ?? '—',
                          titleSize: 21,
                          footer: 'правила / черты',
                          onTap: profile == null ? null : () => _push(KibbeScreen(profile: profile)),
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
