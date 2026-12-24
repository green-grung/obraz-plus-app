import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'shapes.dart';

const kNavHeight = 112.0;

/// Нижняя панель: розовая дуга, профиль слева, цветок-«домой» в центре, гардероб справа.
class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: kNavHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned.fill(child: CustomPaint(painter: _ArcPainter())),
          Positioned(
            left: 37,
            bottom: 10,
            child: _CircleButton(
              selected: index == 0,
              onTap: () => onTap(0),
              tooltip: 'Профиль и настройки',
              child: Transform.rotate(angle: -math.pi / 30, child: const ProfileGlyph(size: 37)),
            ),
          ),
          Positioned(
            right: 37,
            bottom: 10,
            child: _CircleButton(
              selected: index == 2,
              onTap: () => onTap(2),
              tooltip: 'Гардероб',
              child: Transform.rotate(angle: math.pi / 10, child: const HangerGlyph(size: 41)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Tooltip(
                message: 'Главная',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(1),
                  child: const Flower(
                    size: 100,
                    fill: AppColors.pink,
                    stroke: AppColors.rose,
                    strokeWidth: 3,
                    rotation: math.pi / 4,
                    dotColor: AppColors.rose,
                    dotRadius: 10,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.child, required this.onTap, required this.selected, required this.tooltip});
  final Widget child;
  final VoidCallback onTap;
  final bool selected;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: AppColors.rose,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(dimension: 60, child: Center(child: child)),
          ),
        ),
      );
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height;
    final path = Path()
      ..moveTo(0, h - 22)
      ..quadraticBezierTo(s.width / 2, h - 105, s.width, h - 22)
      ..lineTo(s.width, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.pink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
