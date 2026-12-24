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
        : OutfitCollage(items: outfit.items, height: height, width: width ?? height * OutfitCollage.aspectRatio, layout: outfit.layout);
    return RotatedBox(quarterTurns: quarterTurns, child: child);
  }
}

class OutfitCollage extends StatelessWidget {
  const OutfitCollage({super.key, required this.items, required this.height, required this.width, this.showMannequin = true, this.layout = const {}, this.wrapPart});
  static const aspectRatio = 0.55;
  final List<ClothingItem> items;
  final double height;
  final double width;
  final bool showMannequin;
  final Map<String, OutfitPartTransform> layout;
  final Widget Function(ClothingItem item, Size canvas, Widget child)? wrapPart;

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

    final h = height, w = width;

    final positioned = <String>{};

    Widget at(ClothingItem? item, double t, double hh, {double l = 0, double ww = 1}) {
      if (item == null || !positioned.add(item.id)) return const SizedBox.shrink();
      final part = layout[item.id] ?? const OutfitPartTransform();
      Widget image = AppImage(item.imageUrl, fit: BoxFit.contain);
      if (wrapPart != null) image = wrapPart!(item, Size(w, h), image);
      return Positioned(
        left: w * (l + part.x),
        top: h * (t + part.y),
        width: w * ww,
        height: h * hh,
        child: Transform.rotate(
          angle: part.rotation,
          child: Transform.scale(scale: part.scale, child: image),
        ),
      );
    }

    Widget accessory(ClothingItem item) {
      final name = item.name.toLowerCase();
      final kind = item.kind?.toLowerCase() ?? '';
      bool matches(String pattern) => RegExp(pattern).hasMatch('$kind $name');
      if (matches('головн|шляп|панам|кепк|берет|шапк|бейсболк')) {
        return at(item, 0.0, 0.16, l: 0.26, ww: 0.48);
      }
      if (matches('очк|серьг')) {
        return at(item, 0.08, 0.10, l: 0.28, ww: 0.44);
      }
      if (matches('бус[аы]|колье|ожерель|цепочк|кулон|подвеск|шарф|платок')) {
        return at(item, 0.16, 0.14, l: 0.31, ww: 0.38);
      }
      if (matches('ремен|ремн|пояс')) {
        return at(item, 0.36, 0.13, l: 0.19, ww: 0.62);
      }
      if (matches('браслет|час[ыов]|перчатк')) {
        return at(item, 0.34, 0.11, l: 0.72, ww: 0.24);
      }
      if (kind == 'украшение') return at(item, 0.16, 0.14, l: 0.31, ww: 0.38);
      return at(item, 0.32, 0.22, l: 0.62, ww: 0.42);
    }

    return SizedBox(
      width: w,
      height: h,
      child: Stack(clipBehavior: wrapPart == null ? Clip.none : Clip.hardEdge, children: [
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
        for (final item in items.where((item) => item.category == ClothingCategory.accessory))
          accessory(item),
        for (final (index, item) in items.indexed)
          at(item, 0.12 + ((index * 0.18) % 0.72), 0.22, l: index.isEven ? 0 : 0.55, ww: 0.45),
      ]),
    );
  }
}
