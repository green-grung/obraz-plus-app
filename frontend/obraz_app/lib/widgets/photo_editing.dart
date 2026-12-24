import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../data/local_images.dart';
import '../models/models.dart';

enum PhotoEdit { crop, rotate, brightness }

Future<PickedPhoto?> editPhoto(
  BuildContext context,
  PickedPhoto? photo,
  String? url,
  PhotoEdit edit,
) async {
  final bytes = photo?.bytes ?? await loadPhoto(url!);
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final source = (await codec.getNextFrame()).image;
    try {
      if (!context.mounted) return null;
      final width = source.width;
      final height = source.height;
      final bounds = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
      final contour = edit == PhotoEdit.crop ? await _pickContour(context, source) : null;
      if (!context.mounted || (edit == PhotoEdit.crop && contour == null)) return null;
      final crop = contour?.getBounds() ?? bounds;
      final brightness = edit == PhotoEdit.brightness ? await _pickBrightness(context, bytes) : 0.0;
      if (brightness == null) return null;
      final sourceRect = Rect.fromLTRB(
        crop.left.floorToDouble(), crop.top.floorToDouble(),
        crop.right.ceilToDouble(), crop.bottom.ceilToDouble(),
      );
      final rotate = edit == PhotoEdit.rotate;
      final targetWidth = rotate ? height : sourceRect.width.toInt();
      final targetHeight = rotate ? width : sourceRect.height.toInt();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      if (rotate) {
        canvas.translate(0, width.toDouble());
        canvas.rotate(-math.pi / 2);
      }
      if (contour != null) {
        canvas.translate(-sourceRect.left, -sourceRect.top);
        canvas.clipPath(contour);
      }
      final paint = Paint();
      if (edit == PhotoEdit.brightness) {
        paint.colorFilter = _brightnessFilter(brightness);
      }
      canvas.drawImageRect(source, sourceRect,
          contour == null ? Rect.fromLTWH(0, 0, sourceRect.width, sourceRect.height) : sourceRect, paint);
      final picture = recorder.endRecording();
      try {
        final result = await picture.toImage(targetWidth, targetHeight);
        try {
          final data = await result.toByteData(format: ui.ImageByteFormat.png);
          return PickedPhoto(data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), 'edited.png');
        } finally {
          result.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      source.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<Uint8List> loadPhoto(String url) async {
  if (url.startsWith('asset://')) {
    return (await rootBundle.load(url.substring(8))).buffer.asUint8List();
  }
  if (url.startsWith('mem://')) {
    return LocalImages.get(url)!;
  }
  final response = await http.get(Uri.base.resolve(url)).timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) throw StateError('Фото недоступно');
  return response.bodyBytes;
}

ColorFilter _brightnessFilter(double value) {
  final shift = value * 100;
  return ColorFilter.matrix([
    1, 0, 0, 0, shift,
    0, 1, 0, 0, shift,
    0, 0, 1, 0, shift,
    0, 0, 0, 1, 0,
  ]);
}

Future<double?> _pickBrightness(BuildContext context, Uint8List bytes) {
  var value = 0.0;
  return showDialog<double>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('Яркость'),
        content: SizedBox(
          width: 280,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: math.min(200, MediaQuery.sizeOf(context).height * 0.3),
              child: ColorFiltered(
                colorFilter: _brightnessFilter(value),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            Slider(
              value: value, min: -1, max: 1, divisions: 20,
              label: '${(value * 100).round()}%',
              onChanged: (next) => update(() => value = next),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(context, value), child: const Text('Применить')),
        ],
      ),
    ),
  );
}

Future<Path?> _pickContour(BuildContext context, ui.Image source) {
  final original = Size(source.width.toDouble(), source.height.toDouble());
  final points = <Offset>[];
  Path? selection;

  return showDialog<Path>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('Вырезать по контуру'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Обведи пальцем или мышью нужную часть фото одним движением.'),
            const SizedBox(height: 8),
            SizedBox(
              height: math.min(380, MediaQuery.sizeOf(context).height * 0.44),
              child: LayoutBuilder(builder: (context, constraints) {
                final preview = applyBoxFit(BoxFit.contain, original, constraints.biggest).destination;
                final scale = preview.width / original.width;

                Offset toImage(Offset position) => Offset(
                      position.dx.clamp(0.0, preview.width).toDouble() / scale,
                      position.dy.clamp(0.0, preview.height).toDouble() / scale,
                    );

                return Center(
                  child: SizedBox.fromSize(
                    size: preview,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanDown: (event) => update(() {
                        selection = null;
                        points
                          ..clear()
                          ..add(toImage(event.localPosition));
                      }),
                      onPanUpdate: (event) => update(() => points.add(toImage(event.localPosition))),
                      onPanEnd: (_) => update(() {
                        if (_hasArea(points, scale)) {
                          selection = Path()..addPolygon(points, true);
                        } else {
                          points.clear();
                        }
                      }),
                      onPanCancel: () => update(points.clear),
                      child: CustomPaint(
                        foregroundPainter: _ContourPainter(
                          selection ?? (points.isEmpty ? Path() : (Path()..addPolygon(points, false))),
                          scale,
                          closed: selection != null,
                        ),
                        child: RawImage(image: source, fit: BoxFit.fill),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          TextButton(
            onPressed: points.isEmpty ? null : () => update(() {
              points.clear();
              selection = null;
            }),
            child: const Text('Сбросить'),
          ),
          TextButton(
            onPressed: selection == null ? null : () => Navigator.pop(context, selection),
            child: const Text('Вырезать'),
          ),
        ],
      ),
    ),
  );
}

bool _hasArea(List<Offset> points, double scale) {
  if (points.length < 3) return false;
  var area = 0.0;
  var previous = points.last;
  for (final point in points) {
    area += previous.dx * point.dy - point.dx * previous.dy;
    previous = point;
  }
  return area.abs() * scale * scale >= 16;
}

class _ContourPainter extends CustomPainter {
  const _ContourPainter(this.contour, this.scale, {required this.closed});

  final Path contour;
  final double scale;
  final bool closed;

  @override
  void paint(Canvas canvas, Size size) {
    final path = contour.transform(Matrix4.diagonal3Values(scale, scale, 1).storage);
    if (closed) {
      final shade = Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), path);
      canvas.drawPath(shade, Paint()..color = const Color(0x94000000));
    }
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 4
      ..color = const Color(0xCC47232E));
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2
      ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ContourPainter oldDelegate) =>
      oldDelegate.contour != contour || oldDelegate.scale != scale || oldDelegate.closed != closed;
}
