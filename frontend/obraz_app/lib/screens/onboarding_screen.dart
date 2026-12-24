import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/onboarding_storage.dart';
import '../theme.dart';
import '../widgets/onboarding_parts.dart';
import 'auth_screens.dart';

/// Шаги 1–3 знакомства с приложением. Дальше — регистрация (шаг 4).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Slide {
  const _Slide(this.title, this.text, this.art);
  final String title;
  final String text;
  final Widget art;
}

const _slides = [
  _Slide(
    'Твой шкаф — твоё главное вдохновение',
    'Забудь про «нечего надеть». ИИ-агент соберет стильные образы на каждый день из вещей, которые у тебя уже есть',
    _WardrobeArt(),
  ),
  _Slide(
    'Гардероб, созданный под твою внешность',
    'Загрузи всего одно селфи, нейросеть определит твой цветотип по 12-сезонной системе и тип по Кибби.',
    _PortraitArt(),
  ),
  _Slide(
    'Готовый аутфит под погоду и планы',
    'Выбери повод — от учебы до свидания. ИИ предложит 5 готовых сочетаний, объяснит выбор и подскажет, чего не хватает в базе',
    _OutfitArt(),
  ),
];

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _slides.length - 1;

  void _toRegister() {
    OnboardingStorage.markSeen();
    Navigator.of(context).pushReplacement(fadeRoute(const RegisterScreen()));
  }

  void _next() {
    if (_isLast) return _toRegister();
    _controller.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(children: [
            OnboardingHeader(onSkip: _toRegister),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => _SlideView(slide: _slides[i]),
              ),
            ),
            OnboardingBottom(step: _page, label: _isLast ? 'Начать' : 'Далее', onTap: _next),
          ]),
        ),
      );
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width - 40;
    final height = math.min(width * 343 / 353, size.height * 0.42);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Column(children: [
        SizedBox(
          width: double.infinity,
          height: height,
          child: ClipRRect(borderRadius: BorderRadius.circular(32), child: slide.art),
        ),
        const SizedBox(height: 32),
        OnboardingTitle(title: slide.title, text: slide.text),
      ]),
    );
  }
}

/// Слайд 1: телефон, свитер и джинсы на розовом фоне.
class _WardrobeArt extends StatelessWidget {
  const _WardrobeArt();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.pinkSoft,
        child: LayoutBuilder(builder: (_, c) {
          final s = math.min(c.maxWidth / 353, c.maxHeight / 343);
          final ox = (c.maxWidth - 353 * s) / 2;
          final oy = (c.maxHeight - 343 * s) / 2;
          Widget at(double l, double t, double w, double h, Widget child, {double rot = 0}) => Positioned(
                left: ox + l * s,
                top: oy + t * s,
                width: w * s,
                height: h * s,
                child: rot == 0 ? child : Transform.rotate(angle: rot, child: child),
              );
          return Stack(clipBehavior: Clip.hardEdge, children: [
            at(41, 62, 274, 274, const DecoratedBox(decoration: BoxDecoration(color: AppColors.pinkCircle, shape: BoxShape.circle))),
            at(88, 298, 186, 22, const DecoratedBox(decoration: BoxDecoration(color: AppColors.pinkBlob, borderRadius: BorderRadius.all(Radius.elliptical(93, 11))))),
            at(108, 26, 152, 286, _Phone(scale: s), rot: 0.07),
            at(274, 54, 22, 22, Icon(Icons.add, color: AppColors.rose, size: 22 * s)),
            at(54, 278, 26, 26, Icon(Icons.add, color: AppColors.rose, size: 26 * s)),
            at(46, 44, 164, 164, Image.asset('assets/mock/clothes/jumper.png', fit: BoxFit.contain, semanticLabel: 'Зелёный свитер'), rot: -0.18),
            at(148, 132, 168, 196, Image.asset('assets/mock/clothes/jeans.png', fit: BoxFit.contain, semanticLabel: 'Джинсы'), rot: 0.12),
          ]);
        }),
      );
}

class _Phone extends StatelessWidget {
  const _Phone({required this.scale});
  final double scale;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(30 * scale),
          border: Border.all(color: AppColors.wineText, width: 4.5 * scale),
        ),
        padding: EdgeInsets.all(9 * scale),
        child: Stack(children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(22 * scale),
                border: Border.all(color: AppColors.line, width: 1.2 * scale),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Transform.translate(
              offset: Offset(0, -9 * scale),
              child: Container(
                width: 52 * scale,
                height: 14 * scale,
                decoration: BoxDecoration(
                  color: AppColors.wineText,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(8 * scale)),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: 10 * scale),
              child: Container(
                width: 50 * scale,
                height: 3 * scale,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
        ]),
      );
}

/// Слайд 2: портрет на градиенте.
class _PortraitArt extends StatelessWidget {
  const _PortraitArt();

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/onboarding/portrait.png',
        fit: BoxFit.cover,
        alignment: const Alignment(0, 0.3),
        semanticLabel: 'Портрет девушки на цветном градиенте',
      );
}

/// Слайд 3: карточка готового образа.
class _OutfitArt extends StatelessWidget {
  const _OutfitArt();

  Widget _tile(String asset, String label) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.pink, width: 1.4),
        ),
        child: Image.asset(asset, fit: BoxFit.contain, semanticLabel: label),
      );

  Widget _tag(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: const ShapeDecoration(color: AppColors.pink, shape: StadiumBorder()),
        child: Text(label, style: AppText.base(size: 12.5, color: AppColors.wineText, weight: FontWeight.w500)),
      );

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.cream,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [_tag('Повседневное'), const SizedBox(width: 8), _tag('+15°C')]),
            const SizedBox(height: 10),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _tile('assets/onboarding/look.png', 'Образ: чёрное платье, шляпа и сандалии')),
                const SizedBox(width: 10),
                SizedBox(
                  width: 70,
                  child: Column(children: [
                    Expanded(child: _tile('assets/onboarding/hat.png', 'Соломенная шляпа')),
                    const SizedBox(height: 7),
                    Expanded(child: _tile('assets/mock/clothes/dress.png', 'Чёрное платье')),
                    const SizedBox(height: 7),
                    Expanded(child: _tile('assets/onboarding/sandals.png', 'Сандалии')),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                const Icon(Icons.auto_awesome_outlined, color: AppColors.wine, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('Совет к покупке', style: AppText.base(size: 12.5, color: AppColors.wineText, weight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('Добавь к наряду оверсайз бомбер',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.base(size: 12, color: AppColors.muted)),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      );
}
