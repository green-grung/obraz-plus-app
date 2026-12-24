import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../data/repository.dart' show ApiException;
import '../data/style_catalog.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shapes.dart';
import 'color_type_intro_screen.dart';

Color hexColor(String hex) {
  var h = hex.replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  return Color(int.tryParse(h, radix: 16) ?? 0xFFCCCCCC);
}

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: ScreenHeading(title: title)),
              ...children,
            ],
          ),
        ),
      );
}

class _Pad extends StatelessWidget {
  const _Pad(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: child);
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.title, required this.text});
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => _Pad(CreamCard(
        color: AppColors.wine,
        radius: 32,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppText.base(size: 26, color: AppColors.cream, weight: FontWeight.w500, height: 1.3)),
          const SizedBox(height: 10),
          Text(text, style: AppText.base(size: 12.5, color: AppColors.cream, height: 1.6)),
        ]),
      ));
}

class _H extends StatelessWidget {
  const _H(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: Text(text, style: AppText.base(size: 29, color: AppColors.ink, weight: FontWeight.w500)),
      );
}

/// Палитра «крестиками» со сдвигом рядов, как в макете (4 / 3 / 3).
class PaletteFlowers extends StatelessWidget {
  const PaletteFlowers({super.key, required this.colors});
  final List<PaletteColor> colors;

  static const _size = 72.0, _step = 77.0, _rowStep = 56.0;
  static const _rows = [4, 3, 3];
  static const _offsets = [0.0, 42.0, 78.0];

  @override
  Widget build(BuildContext context) {
    final placed = <Widget>[];
    var i = 0, row = 0;
    while (i < colors.length) {
      final n = _rows[row % 3];
      for (var k = 0; k < n && i < colors.length; k++, i++) {
        placed.add(Positioned(
          left: _offsets[row % 3] + k * _step,
          top: row * _rowStep,
          child: Tooltip(
            message: colors[i].name ?? colors[i].hex,
            child: Flower(size: _size, fill: hexColor(colors[i].hex)),
          ),
        ));
      }
      row++;
    }
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: _step * 3 + _size + 1,
          height: (row - 1) * _rowStep + _size,
          child: Stack(children: placed),
        ),
      ),
    );
  }
}

class _FabricRow extends StatelessWidget {
  const _FabricRow(this.fabrics);
  final List<Fabric> fabrics;
  static const size = 50.0;
  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 12,
        children: [
          for (final f in fabrics)
            Column(children: [
              Text(f.label, style: AppText.base(size: 11.5, color: AppColors.cream)),
              const SizedBox(height: 8),
              ClipOval(child: AppImage(f.image, width: size, height: size, fit: BoxFit.cover)),
            ]),
        ],
      );
}

/// Горизонтальная лента карточек «Советы» / «Правила гардероба».
class _TipCarousel extends StatelessWidget {
  const _TipCarousel(this.tips, {this.height = 212});
  final List<StyleTip> tips;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: tips.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final t = tips[i];
            return Container(
              width: 353,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              decoration: BoxDecoration(color: AppColors.wine, borderRadius: BorderRadius.circular(32)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(t.title, style: AppText.base(size: 26, color: AppColors.cream, weight: FontWeight.w500))),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${i + 1} из ${tips.length}', style: AppText.base(size: 11, color: AppColors.cream)),
                  ),
                ]),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(children: [
                    Text(t.text, style: AppText.base(size: 12, color: AppColors.cream, height: 1.6)),
                    for (final b in t.bullets)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text('✓ $b', style: AppText.base(size: 12, color: AppColors.cream, height: 1.55)),
                      ),
                    if (t.fabrics.isNotEmpty) ...[const SizedBox(height: 10), _FabricRow(t.fabrics)],
                  ]),
                ),
              ]),
            );
          },
        ),
      );
}

class _AnalyzeAgain extends StatefulWidget {
  const _AnalyzeAgain({this.fullLength = false});

  final bool fullLength;

  @override
  State<_AnalyzeAgain> createState() => _AnalyzeAgainState();
}

class _AnalyzeAgainState extends State<_AnalyzeAgain> {
  bool _checking = false;

  Future<void> _open() async {
    setState(() => _checking = true);
    final state = context.read<AppState>();
    try {
      final profile = await state.repo.getAppearance();
      if (!mounted) return;
      final used = widget.fullLength
          ? profile?.kibbePhotoUploadedThisMonth
          : profile?.colorPhotoUploadedThisMonth;
      if (used == true) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Вы уже загружали фото в этом месяце'),
            content: const Text('Новое фото можно загрузить с первого числа следующего месяца.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Понятно')),
            ],
          ),
        );
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ColorTypeIntroScreen(fromHome: true, fullLength: widget.fullLength),
      ));
    } on ApiException catch (error) {
      if (mounted) state.showToast('Не удалось проверить загрузку', error.message);
    } catch (_) {
      if (mounted) state.showToast('Не удалось проверить загрузку', 'Попробуй ещё раз');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => _Pad(OutlineButton(
        label: 'Загрузить новое фото',
        icon: Icons.add_a_photo_outlined,
        onTap: _checking ? null : _open,
      ));
}

class ColorTypeScreen extends StatelessWidget {
  const ColorTypeScreen({super.key, required this.profile});
  final AppearanceProfile profile;

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppState>().profile ?? this.profile;
    final info = colorTypeInfo(profile);
    return _Page(title: 'Цветотип', children: [
      _HeroCard(title: info?.title ?? profile.colorType, text: info?.description ?? ''),
      const SizedBox(height: 16),
      _Pad(CreamCard(
        radius: 40,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
        child: Column(children: [
          Text('Основная палитра', style: AppText.base(size: 14, color: AppColors.ink)),
          const SizedBox(height: 16),
          PaletteFlowers(colors: profile.palette),
        ]),
      )),
      if (profile.avoidPalette.isNotEmpty || info != null) ...[
        const SizedBox(height: 16),
        _Pad(CreamCard(
          radius: 40,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(children: [
            Text('Лучше избегать', style: AppText.base(size: 14, color: AppColors.ink)),
            const SizedBox(height: 16),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final c in profile.avoidPalette)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Tooltip(message: c.name ?? c.hex, child: Flower(size: 70, fill: hexColor(c.hex))),
                    ),
                ],
              ),
            ),
            if (info != null) ...[
              const SizedBox(height: 16),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: info.avoidAccent, style: AppText.base(size: 12, color: AppColors.rose)),
                  TextSpan(text: info.avoidRest, style: AppText.base(size: 12, color: AppColors.ink)),
                ]),
                textAlign: TextAlign.center,
                style: const TextStyle(height: 1.15),
              ),
            ],
          ]),
        )),
      ],
      if (info != null) ...[const _H('Советы'), _TipCarousel(info.tips)],
      if (AppConfig.appearanceAnalysisEnabled) ...[
        const SizedBox(height: 16),
        const _AnalyzeAgain(),
      ],
    ]);
  }
}

class KibbeScreen extends StatelessWidget {
  const KibbeScreen({super.key, required this.profile});
  final AppearanceProfile profile;

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppState>().profile ?? this.profile;
    final info = kibbeTypeInfo(profile);
    if (info == null) {
      return _Page(title: 'Тип по Кибби', children: [
        _HeroCard(title: profile.kibbeType ?? 'Тип пока не определён', text: profile.silhouetteTips ?? ''),
        if (AppConfig.appearanceAnalysisEnabled) ...[
          const SizedBox(height: 12),
          const _AnalyzeAgain(fullLength: true),
        ],
      ]);
    }
    const traitColors = [
      (AppColors.rose, AppColors.cream),
      (AppColors.wine, AppColors.cream),
      (AppColors.pink, AppColors.wine),
    ];
    return _Page(title: 'Тип по Кибби', children: [
      _HeroCard(title: info.title, text: info.description),
      const _H('Основные черты'),
      for (var i = 0; i < info.traits.length; i++)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: CreamCard(
            color: traitColors[i % 3].$1,
            radius: 24,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Text(info.traits[i], style: AppText.base(size: 12, color: traitColors[i % 3].$2, height: 1.3)),
          ),
        ),
      const _H('Правила гардероба'),
      _TipCarousel(info.rules, height: 236),
      if (info.collage.isNotEmpty) ...[const _H('Коллаж'), _Pad(_Collage(info.collage))],
      if (AppConfig.appearanceAnalysisEnabled) ...[
        const SizedBox(height: 16),
        const _AnalyzeAgain(fullLength: true),
      ],
    ]);
  }
}

class _Collage extends StatelessWidget {
  const _Collage(this.images);
  final List<String> images;
  @override
  Widget build(BuildContext context) {
    final cols = <List<String>>[[], [], []];
    const order = [0, 1, 2, 0, 1, 2, 0];
    for (var i = 0; i < images.length; i++) {
      cols[order[i % order.length]].add(images[i]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var c = 0; c < 3; c++) ...[
          if (c > 0) const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: c == 1 ? 0 : 16),
              child: Column(children: [
                for (final img in cols[c])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: ClipRRect(borderRadius: BorderRadius.circular(10), child: AppImage(img, fit: BoxFit.fitWidth)),
                  ),
              ]),
            ),
          ),
        ],
      ],
    );
  }
}
