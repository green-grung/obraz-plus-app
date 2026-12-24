import 'package:material_ui/material_ui.dart';

import '../screens/stylist_screens.dart' show BrandMark;
import '../theme.dart';
import 'common.dart';
import 'shapes.dart';

/// Общее число шагов знакомства: 3 слайда, регистрация, цветотип.
const kOnboardingSteps = 5;

/// Плавный переход между шагами онбординга и авторизации.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      pageBuilder: (_, _, _) => page,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
    );

/// Шапка: логотип слева, «Пропустить» справа (если есть [onSkip]).
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({super.key, this.onSkip});
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: SizedBox(
          height: 50,
          child: Row(children: [
            Semantics(label: 'Образ+', excludeSemantics: true, child: const BrandMark(scale: 0.82)),
            const Spacer(),
            if (onSkip != null)
              Material(
                color: AppColors.pink,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onSkip,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text('Пропустить', style: AppText.base(size: 14.5, color: AppColors.wineText, weight: FontWeight.w500)),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Индикатор прогресса из цветков: активный — бордовый, остальные — розовые.
class FlowerProgress extends StatelessWidget {
  const FlowerProgress({super.key, required this.step, this.count = kOnboardingSteps});
  final int step;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Шаг ${step + 1} из $count',
        excludeSemantics: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              AnimatedScale(
                scale: i == step ? 1.12 : 1,
                duration: const Duration(milliseconds: 220),
                child: i == step
                    ? const Flower(size: 19, fill: AppColors.wine, dotColor: AppColors.cream, dotRadius: 2.2)
                    : const Flower(size: 17, fill: AppColors.pink, stroke: AppColors.rose, strokeWidth: 0.9, dotColor: AppColors.rose, dotRadius: 1.6),
              ),
            ],
          ],
        ),
      );
}

/// Заголовок и подзаголовок шага по центру.
class OnboardingTitle extends StatelessWidget {
  const OnboardingTitle({super.key, required this.title, required this.text});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(children: [
        Semantics(
          header: true,
          child: Text(title, textAlign: TextAlign.center, style: AppText.base(size: 27, color: AppColors.wine, weight: FontWeight.w500, height: 1.28)),
        ),
        const SizedBox(height: 14),
        Text(text, textAlign: TextAlign.center, style: AppText.base(size: 15, color: AppColors.muted, height: 1.5)),
      ]);
}

/// Нижний блок: цветочный прогресс, главная кнопка и необязательная подпись.
class OnboardingBottom extends StatelessWidget {
  const OnboardingBottom({
    super.key,
    required this.label,
    required this.onTap,
    this.step,
    this.icon = Icons.chevron_right_rounded,
    this.busy = false,
    this.footer,
  });

  final String label;
  final VoidCallback? onTap;
  final int? step;
  final IconData icon;
  final bool busy;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (step != null) ...[FlowerProgress(step: step!), const SizedBox(height: 18)],
          PrimaryButton(label: label, icon: icon, onTap: onTap, busy: busy, height: 52),
          if (footer != null) ...[const SizedBox(height: 14), footer!],
        ]),
      );
}

/// Подчёркнутая бордовая ссылка («У меня уже есть аккаунт»).
class UnderlineLink extends StatelessWidget {
  const UnderlineLink({super.key, required this.label, required this.onTap, this.size = 14.5});
  final String label;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppText.base(size: size, color: AppColors.wine, weight: FontWeight.w500).copyWith(
                decoration: TextDecoration.underline,
                decorationColor: AppColors.wine,
              ),
            ),
          ),
        ),
      );
}
