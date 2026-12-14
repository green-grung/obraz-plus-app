import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import 'common.dart';
import 'shapes.dart';

/// Образ: фото целиком, а если фото нет — коллаж из вещей поверх манекена.
class OutfitVisual extends StatelessWidget {
  const OutfitVisual({super.key, required this.outfit, required this.height, this.width, this.quarterTurns = 0});
  final Outfit outfit;
  final double height;
  final double? width;
  final int quarterTurns;

  @override
  Widget build(BuildContext context) {
    final photo = outfit.imageUrl;
    final child = photo != null
        ? AppImage(photo, height: height, width: width, fit: BoxFit.contain)
        : OutfitCollage(items: outfit.items, height: height, width: width ?? height * 0.55);
    return RotatedBox(quarterTurns: quarterTurns, child: child);
  }
}

class OutfitCollage extends StatelessWidget {
  const OutfitCollage({super.key, required this.items, required this.height, required this.width, this.showMannequin = true});
  final List<ClothingItem> items;
  final double height;
  final double width;
  final bool showMannequin;

  ClothingItem? _first(ClothingCategory c) {
    for (final i in items) {
      if (i.category == c) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final top = _first(ClothingCategory.top);
    final dress = _first(ClothingCategory.dress);
    final bottom = _first(ClothingCategory.bottom);
    final shoes = _first(ClothingCategory.shoes);
    final outer = _first(ClothingCategory.outerwear);
    final acc = _first(ClothingCategory.accessory);
    final h = height, w = width;

    Widget at(ClothingItem? it, double t, double hh, {double l = 0, double ww = 1}) => it == null
        ? const SizedBox.shrink()
        : Positioned(left: w * l, top: h * t, width: w * ww, height: h * hh, child: AppImage(it.imageUrl, fit: BoxFit.contain));

    return SizedBox(
      width: w,
      height: h,
      child: Stack(clipBehavior: Clip.none, children: [
        if (showMannequin)
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              child: Opacity(opacity: 0.9, child: Mannequin(width: h * 88 / 290, showPlus: false, faint: true)),
            ),
          ),
        if (outer != null && (top != null || dress != null)) at(outer, 0.0, 0.44, l: -0.12, ww: 1.24),
        if (dress != null && bottom == null) at(dress, 0.0, 0.8)
        else ...[
          at(bottom, 0.30, 0.58),
          at(top ?? dress ?? outer, 0.0, 0.36),
        ],
        at(shoes, 0.83, 0.17, l: 0.12, ww: 0.76),
        at(acc, 0.32, 0.22, l: 0.62, ww: 0.5),
      ]),
    );
  }
}
