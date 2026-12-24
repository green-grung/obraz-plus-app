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
      final crop = edit == PhotoEdit.crop ? await _pickCrop(context, bytes, bounds.size) : bounds;
      if (crop == null || !context.mounted) return null;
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
      final paint = Paint();
      if (edit == PhotoEdit.brightness) {
        paint.colorFilter = _brightnessFilter(brightness);
      }
      canvas.drawImageRect(source, sourceRect,
          Rect.fromLTWH(0, 0, sourceRect.width, sourceRect.height), paint);
      final picture = recorder.endRecording();
      try {
        final result = await picture.toImage(targetWidth, targetHeight);
        try {
          final data = await result.toByteData(format: ui.ImageByteFormat.png);
          return PickedPhoto(data!.buffer.asUint8List(), 'edited.png');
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

Future<Rect?> _pickCrop(BuildContext context, Uint8List bytes, Size original) {
  Rect? selection;
  Offset? start;
  return showDialog<Rect>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('Обрезать фото'),
        content: SizedBox(
          width: 290,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Протяни рамку вокруг нужной части фото.'),
            const SizedBox(height: 8),
            SizedBox(
              height: math.min(300, MediaQuery.sizeOf(context).height * 0.45),
              child: LayoutBuilder(builder: (context, constraints) {
                final preview = applyBoxFit(BoxFit.contain, original, constraints.biggest).destination;
                final scale = original.width / preview.width;
                final chosen = selection;
                return Center(
                  child: SizedBox.fromSize(
                    size: preview,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (event) => update(() {
                        start = event.localPosition;
                        selection = null;
                      }),
                      onPanUpdate: (event) {
                        final anchor = start;
                        if (anchor == null) return;
                        final rect = Rect.fromPoints(anchor, event.localPosition)
                            .intersect(Offset.zero & preview);
                        update(() => selection = Rect.fromLTRB(
                          rect.left * scale, rect.top * scale,
                          rect.right * scale, rect.bottom * scale,
                        ));
                      },
                      child: Stack(fit: StackFit.expand, children: [
                        Image.memory(bytes, fit: BoxFit.fill),
                        if (chosen != null)
                          Positioned.fromRect(
                            rect: Rect.fromLTRB(
                              chosen.left / scale, chosen.top / scale,
                              chosen.right / scale, chosen.bottom / scale,
                            ),
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 2)),
                              ),
                            ),
                          ),
                      ]),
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
            onPressed: selection != null && selection!.width >= 2 && selection!.height >= 2
                ? () => Navigator.pop(context, selection) : null,
            child: const Text('Применить'),
          ),
        ],
      ),
    ),
  );
}
