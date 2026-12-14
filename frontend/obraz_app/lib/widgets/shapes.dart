import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

import '../theme.dart';

/// Контур логотипа (тот же path, что в assets/brand/logo.svg), бокс 387×387.
const _logoPathData =
    'M246.099 33.9671C216.81 4.67778 169.322 4.67778 140.033 33.9671C110.743 63.2569 140.033 140.033 140.033 140.033'
    'C140.033 140.033 63.2569 110.743 33.9671 140.033C4.67737 169.323 4.67783 216.81 33.9671 246.099'
    'C63.2569 275.389 140.033 246.099 140.033 246.099C140.033 246.099 110.743 322.875 140.033 352.165'
    'C169.323 381.455 216.809 381.455 246.099 352.165C275.389 322.875 246.099 246.099 246.099 246.099'
    'C246.099 246.099 322.875 275.389 352.165 246.099C381.454 216.81 381.455 169.323 352.165 140.033'
    'C322.875 110.743 246.099 140.033 246.099 140.033C246.099 140.033 275.389 63.2569 246.099 33.9671Z';

final Path _logoPath = parseSvgPathData(_logoPathData);
const _logoBox = 387.0;

/// Цветок-логотип: палитра, навигация, иконка «Тип фигуры», фон карточек.
/// [strokeWidth] — внешняя обводка в логических пикселях.
class Flower extends StatelessWidget {
  const Flower({
    super.key,
    required this.size,
    this.fill = AppColors.pink,
    this.stroke,
    this.strokeWidth = 0,
    this.rotation = 0,
    this.dotColor,
    this.dotRadius = 0,
  });

  final double size;
  final Color? fill;
  final Color? stroke;
  final double strokeWidth;
  final double rotation;
  final Color? dotColor;
  final double dotRadius;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _FlowerPainter(fill, stroke, strokeWidth, rotation, dotColor, dotRadius),
        ),
      );
}

class _FlowerPainter extends CustomPainter {
  _FlowerPainter(this.fill, this.stroke, this.strokeWidth, this.rotation, this.dotColor, this.dotRadius);
  final Color? fill;
  final Color? stroke;
  final double strokeWidth;
  final double rotation;
  final Color? dotColor;
  final double dotRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final pad = strokeWidth;
    final scale = (size.width - pad * 2) / _logoBox;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(rotation);
    canvas.translate(-_logoBox * scale / 2, -_logoBox * scale / 2);
    canvas.scale(scale);
    if (stroke != null && strokeWidth > 0) {
      // внешняя обводка: двойная ширина, внутреннюю половину перекрывает заливка
      final w = strokeWidth * 2 / scale;
      if (fill == null) {
        canvas.save();
        canvas.clipPath(
          Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTWH(-200, -200, 800, 800)), _logoPath),
        );
      }
      canvas.drawPath(_logoPath, Paint()..style = PaintingStyle.stroke..strokeWidth = w..color = stroke!);
      if (fill == null) canvas.restore();
    }
    if (fill != null) canvas.drawPath(_logoPath, Paint()..color = fill!);
    canvas.restore();
    if (dotColor != null && dotRadius > 0) {
      canvas.drawCircle(size.center(Offset.zero), dotRadius, Paint()..color = dotColor!);
    }
  }

  @override
  bool shouldRepaint(_FlowerPainter old) =>
      old.fill != fill || old.stroke != stroke || old.rotation != rotation || old.dotColor != dotColor;
}

/// Пунктирный манекен из раздела «Наряды». Бокс 88×290.
class Mannequin extends StatelessWidget {
  const Mannequin({super.key, this.width = 88, this.showPlus = true, this.faint = false});
  final double width;
  final bool showPlus;
  final bool faint;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 290 / 88,
        child: CustomPaint(painter: _MannequinPainter(showPlus, faint)),
      );
}

class _MannequinPainter extends CustomPainter {
  _MannequinPainter(this.plus, this.faint);
  final bool plus;
  final bool faint;

  static Path body() {
    // правая половина, потом зеркало
    final p = Path()
      ..moveTo(38, 2)
      ..lineTo(50, 2)
      ..quadraticBezierTo(53, 2, 53, 6)
      ..lineTo(53, 13)
      ..cubicTo(56, 22, 72, 24, 80, 32)
      ..cubicTo(86, 38, 84, 54, 82, 62)
      ..cubicTo(78, 78, 66, 92, 66, 104)
      ..cubicTo(66, 118, 82, 126, 85, 146)
      ..cubicTo(87, 158, 85, 168, 84, 176)
      ..quadraticBezierTo(66, 180, 44, 179)
      ..quadraticBezierTo(22, 180, 4, 176)
      ..cubicTo(3, 168, 1, 158, 3, 146)
      ..cubicTo(6, 126, 22, 118, 22, 104)
      ..cubicTo(22, 92, 10, 78, 6, 62)
      ..cubicTo(4, 54, 2, 38, 8, 32)
      ..cubicTo(16, 24, 32, 22, 35, 13)
      ..lineTo(35, 6)
      ..quadraticBezierTo(35, 2, 38, 2)
      ..close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 88);
    final strokeColor = faint ? AppColors.pink : AppColors.rose;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = strokeColor;
    final b = body();
    if (!faint) canvas.drawPath(b, Paint()..color = AppColors.pink);
    canvas.drawPath(dashPath(b, dashArray: CircularIntervalList([6.0, 3.0])), stroke);
    // стойка
    final pole = Path()
      ..moveTo(40, 180)
      ..lineTo(40, 276)
      ..moveTo(48, 180)
      ..lineTo(48, 276);
    canvas.drawPath(dashPath(pole, dashArray: CircularIntervalList([5.0, 3.0])), stroke);
    final foot = Path()..addOval(Rect.fromCenter(center: const Offset(44, 282), width: 30, height: 10));
    if (!faint) canvas.drawPath(foot, Paint()..color = AppColors.pink);
    canvas.drawPath(dashPath(foot, dashArray: CircularIntervalList([5.0, 3.0])), stroke);
    if (plus) {
      final pl = Paint()
        ..color = AppColors.rose
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(44, 44), const Offset(44, 82), pl);
      canvas.drawLine(const Offset(25, 63), const Offset(63, 63), pl);
    }
  }

  @override
  bool shouldRepaint(_MannequinPainter old) => old.plus != plus || old.faint != faint;
}

/// Иконка «профиль» для нижней навигации.
class ProfileGlyph extends StatelessWidget {
  const ProfileGlyph({super.key, this.size = 32, this.color = AppColors.pink});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _ProfilePainter(color)));
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.09
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(Offset(s.width / 2, s.height * 0.28), s.width * 0.2, p);
    final body = Path()
      ..moveTo(s.width * 0.12, s.height * 0.92)
      ..cubicTo(s.width * 0.12, s.height * 0.6, s.width * 0.88, s.height * 0.6, s.width * 0.88, s.height * 0.92)
      ..close();
    canvas.drawPath(body, p);
  }

  @override
  bool shouldRepaint(_ProfilePainter old) => old.color != color;
}

/// Иконка «вешалка» для нижней навигации.
class HangerGlyph extends StatelessWidget {
  const HangerGlyph({super.key, this.size = 36, this.color = AppColors.pink});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _HangerPainter(color)));
}

class _HangerPainter extends CustomPainter {
  _HangerPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.save();
    canvas.translate(w / 2, s.height / 2);
    canvas.rotate(-math.pi / 14);
    canvas.translate(-w / 2, -s.height / 2);
    final path = Path()
      ..moveTo(w * 0.40, w * 0.22)
      ..cubicTo(w * 0.40, w * 0.08, w * 0.62, w * 0.08, w * 0.62, w * 0.22)
      ..cubicTo(w * 0.62, w * 0.32, w * 0.52, w * 0.34, w * 0.51, w * 0.42)
      ..lineTo(w * 0.08, w * 0.70)
      ..quadraticBezierTo(w * 0.02, w * 0.78, w * 0.12, w * 0.78)
      ..lineTo(w * 0.90, w * 0.78)
      ..quadraticBezierTo(w * 0.98, w * 0.78, w * 0.92, w * 0.70)
      ..lineTo(w * 0.51, w * 0.42);
    canvas.drawPath(path, p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HangerPainter old) => old.color != color;
}

/// Тонкая шеврон-стрелка «›» как в списках настроек.
class Chevron extends StatelessWidget {
  const Chevron({super.key, this.color = AppColors.wine, this.size = 14, this.left = false});
  final Color color;
  final double size;
  final bool left;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 0.6,
        height: size,
        child: CustomPaint(painter: _ChevronPainter(color, left)),
      );
}

class _ChevronPainter extends CustomPainter {
  _ChevronPainter(this.color, this.left);
  final Color color;
  final bool left;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.32
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final a = left ? s.width * 0.8 : s.width * 0.2;
    final b = left ? s.width * 0.2 : s.width * 0.8;
    canvas.drawPath(
      Path()
        ..moveTo(a, s.height * 0.12)
        ..lineTo(b, s.height * 0.5)
        ..lineTo(a, s.height * 0.88),
      p,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) => old.color != color;
}
