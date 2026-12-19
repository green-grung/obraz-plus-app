import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../data/local_images.dart';
import '../models/models.dart';

enum PhotoEdit { crop, rotate, brightness }

Future<PickedPhoto> editPhoto(
  PickedPhoto? photo,
  String? url,
  PhotoEdit edit, {
  double brightness = 0,
}) async {
  final bytes = photo?.bytes ?? await _loadPhoto(url!);
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final source = (await codec.getNextFrame()).image;
    try {
      final width = source.width;
      final height = source.height;
      final square = math.min(width, height);
      final crop = edit == PhotoEdit.crop;
      final rotate = edit == PhotoEdit.rotate;
      final targetWidth = crop ? square : rotate ? height : width;
      final targetHeight = crop ? square : rotate ? width : height;
      final bounds = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
      final sourceRect = crop
          ? Rect.fromCenter(center: bounds.center, width: square.toDouble(), height: square.toDouble())
          : bounds;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      if (rotate) {
        canvas.translate(0, width.toDouble());
        canvas.rotate(-math.pi / 2);
      }
      final paint = Paint();
      if (edit == PhotoEdit.brightness) {
        final shift = brightness * 100;
        paint.colorFilter = ColorFilter.matrix([
          1, 0, 0, 0, shift,
          0, 1, 0, 0, shift,
          0, 0, 1, 0, shift,
          0, 0, 0, 1, 0,
        ]);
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

Future<Uint8List> _loadPhoto(String url) async {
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

Future<double?> pickBrightness(BuildContext context) => showDialog<double>(
      context: context,
      builder: (context) {
        var value = 0.0;
        return StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: const Text('Яркость'),
            content: Slider(
              value: value,
              min: -1,
              max: 1,
              divisions: 20,
              label: '${(value * 100).round()}%',
              onChanged: (next) => update(() => value = next),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
              TextButton(onPressed: () => Navigator.pop(context, value), child: const Text('Применить')),
            ],
          ),
        );
      },
    );
