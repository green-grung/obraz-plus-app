import 'dart:typed_data';

import 'enums.dart';

export 'enums.dart';

// Модели повторяют JSON-формат из раздела «3. Форматы данных для mock»
// документа «Образ+ БД.docx». Поля, которых в схеме БД пока нет, помечены
// «расширение» и перечислены в INTEGRATION.md.

/// Пользователь (`users`).
class AppUser {
  AppUser({
    required this.id,
    required this.email,
    required this.name,
    this.nickname,
    this.avatarUrl,
    this.subscription = 'basic',
  });

  final String id;
  String email;
  String name;
  String? nickname; // расширение
  String? avatarUrl; // расширение
  String subscription; // расширение: basic | plus

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        email: j['email'] as String? ?? '',
        name: j['name'] as String? ?? '',
        nickname: j['nickname'] as String?,
        avatarUrl: j['avatar_url'] as String?,
        subscription: j['subscription'] as String? ?? 'basic',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'nickname': nickname,
        'avatar_url': avatarUrl,
        'subscription': subscription,
      };
}

/// Цвет палитры. В `appearance_profiles.palette` (JSON).
class PaletteColor {
  const PaletteColor(this.hex, [this.name]);
  final String hex;
  final String? name;

  factory PaletteColor.fromJson(dynamic j) => j is String
      ? PaletteColor(j)
      : PaletteColor((j as Map)['hex'] as String, j['name'] as String?);

  Map<String, dynamic> toJson() => {'hex': hex, if (name != null) 'name': name};
}

/// Профиль внешности (`appearance_profiles`).
class AppearanceProfile {
  AppearanceProfile({
    required this.colorType,
    required this.kibbeType,
    required this.palette,
    this.avoidPalette = const [],
    this.silhouetteTips,
    this.demo = false,
    this.colorDetails,
    this.kibbeDetails,
    this.colorPhotoUploadedThisMonth = false,
    this.kibbePhotoUploadedThisMonth = false,
  });

  /// Код цветотипа, например `deep_autumn`.
  final String colorType;

  /// Код типа по Кибби, например `theatrical_romantic`.
  final String? kibbeType;

  /// Лучшие цвета.
  final List<PaletteColor> palette;

  /// Цвета, которых лучше избегать. Расширение: в БД лежит внутри palette JSON
  /// как `{"best": [...], "avoid": [...]}` — поддерживаем оба формата.
  final List<PaletteColor> avoidPalette;
  final String? silhouetteTips;
  final bool demo;
  final Map<String, dynamic>? colorDetails;
  final Map<String, dynamic>? kibbeDetails;
  final bool colorPhotoUploadedThisMonth;
  final bool kibbePhotoUploadedThisMonth;

  factory AppearanceProfile.fromJson(Map<String, dynamic> j) {
    final raw = j['palette'];
    List<PaletteColor> best = [];
    List<PaletteColor> avoid = [];
    if (raw is List) {
      best = raw.map(PaletteColor.fromJson).toList();
    } else if (raw is Map) {
      best = ((raw['best'] as List?) ?? []).map(PaletteColor.fromJson).toList();
      avoid = ((raw['avoid'] as List?) ?? []).map(PaletteColor.fromJson).toList();
    }
    return AppearanceProfile(
      colorType: j['color_type'] as String,
      kibbeType: j['kibbe_type'] as String?,
      palette: best,
      avoidPalette: avoid,
      silhouetteTips: j['silhouette_tips'] as String?,
      demo: j['demo'] as bool? ?? false,
      colorDetails: j['color_details'] as Map<String, dynamic>?,
      kibbeDetails: j['kibbe_details'] as Map<String, dynamic>?,
      colorPhotoUploadedThisMonth: j['color_photo_uploaded_this_month'] == true,
      kibbePhotoUploadedThisMonth: j['kibbe_photo_uploaded_this_month'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'color_type': colorType,
        'kibbe_type': kibbeType,
        'palette': {
          'best': palette.map((c) => c.toJson()).toList(),
          'avoid': avoidPalette.map((c) => c.toJson()).toList(),
        },
        'silhouette_tips': silhouetteTips,
        if (demo) 'demo': true,
        if (colorDetails != null) 'color_details': colorDetails,
        if (kibbeDetails != null) 'kibbe_details': kibbeDetails,
        'color_photo_uploaded_this_month': colorPhotoUploadedThisMonth,
        'kibbe_photo_uploaded_this_month': kibbePhotoUploadedThisMonth,
      };
}

/// Вещь гардероба (`clothing_items`).
class ClothingItem {
  ClothingItem({
    required this.id,
    required this.name,
    required this.category,
    required this.imageUrl,
    this.colorName,
    this.colorHex,
    this.brand,
    this.size,
    this.seasons = const {},
    this.styleTags = const [],
    this.kind,
    this.material,
    this.note,
    this.backgroundRemoved = true,
    this.createdAt,
  });

  final String id;
  String name;
  ClothingCategory category;
  String imageUrl;
  String? colorName;
  String? colorHex;
  String? brand;
  String? size;
  Set<Season> seasons;
  List<String> styleTags;

  String? kind; // расширение: «Тип одежды» (Джемпер)
  String? material; // расширение
  String? note; // расширение: «Заметка»
  bool backgroundRemoved; // расширение: результат обработки фото
  DateTime? createdAt; // расширение (created_at)

  int get categoryId => category.id;

  factory ClothingItem.fromJson(Map<String, dynamic> j) => ClothingItem(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        category: j['category'] != null
            ? ClothingCategory.fromCode(j['category'] as String)
            : ClothingCategory.fromId(j['category_id'] as int?),
        imageUrl: j['image_url'] as String? ?? '',
        colorName: j['color_name'] as String?,
        colorHex: j['color_hex'] as String?,
        brand: j['brand'] as String?,
        size: j['size'] as String?,
        seasons: ((j['seasons'] as List?) ?? [])
            .map((s) => Season.fromCode(s as String))
            .whereType<Season>()
            .toSet(),
        styleTags: ((j['style_tags'] as List?) ?? []).cast<String>().toList(),
        kind: j['kind'] as String?,
        material: j['material'] as String?,
        note: j['note'] as String?,
        backgroundRemoved: j['background_removed'] as bool? ?? true,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'] as String) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category_id': category.id,
        'category': category.code,
        'image_url': imageUrl,
        'color_name': colorName,
        'color_hex': colorHex,
        'brand': brand,
        'size': size,
        'seasons': seasons.map((s) => s.code).toList(),
        'style_tags': styleTags,
        'kind': kind,
        'material': material,
        'note': note,
        'background_removed': backgroundRemoved,
        'created_at': createdAt?.toIso8601String(),
      };

  /// Поля, которые можно менять через `PATCH /wardrobe/{id}`.
  Map<String, dynamic> toPatch() => Map.of(toJson())
    ..remove('id')
    ..remove('image_url')
    ..remove('created_at')
    ..remove('background_removed');
}

/// Образ (`outfits` + `outfit_items`).
class OutfitPartTransform {
  const OutfitPartTransform({this.x = 0, this.y = 0, this.scale = 1, this.rotation = 0});
  final double x;
  final double y;
  final double scale;
  final double rotation;

  factory OutfitPartTransform.fromJson(Map<String, dynamic> json) => OutfitPartTransform(
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        scale: (json['scale'] as num).toDouble(),
        rotation: (json['rotation'] as num).toDouble(),
      );

  Map<String, double> toJson() => {'x': x, 'y': y, 'scale': scale, 'rotation': rotation};
}

class Outfit {
  static const stylistTag = 'Создано ИИ-стилистом';
  Outfit({
    required this.id,
    required this.name,
    required this.items,
    this.explanation,
    this.occasion,
    this.seasons = const {},
    this.tags = const [],
    this.note,
    this.imageUrl,
    this.favorite = false,
    this.generated = false,
    this.candidateId,
    this.previewOnly = false,
    this.review,
    this.createdAt,
    this.layout = const {},
  });

  final String id;
  String name;
  List<ClothingItem> items;
  String? explanation;

  Occasion? occasion; // расширение: «Категория» (повод)
  Set<Season> seasons; // расширение
  List<String> tags; // расширение
  String? note; // расширение
  String? imageUrl; // расширение: фото образа целиком
  bool favorite; // расширение: «Любимые»
  bool generated; // создан ИИ (есть request_id)
  final String? candidateId;
  final bool previewOnly;
  final OutfitReview? review;
  DateTime? createdAt;
  final Map<String, OutfitPartTransform> layout;
  List<String> get displayTags => generated && !tags.contains(stylistTag) ? [...tags, stylistTag] : tags;

  factory Outfit.fromJson(Map<String, dynamic> j) => Outfit(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        items: ((j['items'] as List?) ?? [])
            .map((e) => ClothingItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        explanation: j['explanation'] as String?,
        occasion: Occasion.fromCode(j['occasion'] as String?),
        seasons: ((j['seasons'] as List?) ?? [])
            .map((s) => Season.fromCode(s as String))
            .whereType<Season>()
            .toSet(),
        tags: ((j['tags'] as List?) ?? []).cast<String>().toList(),
        note: j['note'] as String?,
        imageUrl: j['image_url'] as String?,
        layout: (j['layout'] as Map<String, dynamic>? ?? const {}).map(
          (id, value) => MapEntry(id, OutfitPartTransform.fromJson(value as Map<String, dynamic>)),
        ),
        favorite: j['favorite'] as bool? ?? false,
        generated: j['request_id'] != null || (j['generated'] as bool? ?? false),
        previewOnly: j['preview_only'] as bool? ?? false,
        review: j['review'] is Map<String, dynamic>
            ? OutfitReview.fromJson(j['review'] as Map<String, dynamic>)
            : null,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'] as String) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'items': items.map((i) => i.toJson()).toList(),
        'explanation': explanation,
        'occasion': occasion?.code,
        'seasons': seasons.map((s) => s.code).toList(),
        'tags': tags,
        'note': note,
        'image_url': imageUrl,
        'favorite': favorite,
        'layout': layout.map((id, transform) => MapEntry(id, transform.toJson())),
        'generated': generated,
        if (review != null) 'review': review!.toJson(),
        'created_at': createdAt?.toIso8601String(),
      };

  Map<String, dynamic> toPatch() => {
        'name': name,
        'item_ids': items.map((i) => i.id).toList(),
        'occasion': occasion?.code,
        'seasons': seasons.map((s) => s.code).toList(),
        'tags': tags,
        'note': note,
        'favorite': favorite,
        'layout': layout.map((id, transform) => MapEntry(id, transform.toJson())),
        if (candidateId != null) 'candidate_id': candidateId,
      };
}

class OutfitReview {
  const OutfitReview({required this.score, required this.strength, required this.improvement, this.source = 'gemini'});

  final double score;
  final String strength;
  final String improvement;
  final String source;

  factory OutfitReview.fromJson(Map<String, dynamic> json) => OutfitReview(
        score: (json['score'] as num).toDouble(),
        strength: json['strength'] as String,
        improvement: json['improvement'] as String,
        source: json['source'] as String? ?? 'gemini',
      );

  Map<String, dynamic> toJson() => {
        'score': score,
        'strength': strength,
        'improvement': improvement,
        'source': source,
      };
}

/// Рекомендация «что добавить в гардероб» (`recommendations`).
class Recommendation {
  Recommendation({required this.id, required this.description, this.reason, this.priority = 0});
  final String id;
  final String description;
  final String? reason;
  final int priority;

  factory Recommendation.fromJson(Map<String, dynamic> j) => Recommendation(
        id: j['id'] as String,
        description: j['description'] as String? ?? '',
        reason: j['reason'] as String?,
        priority: (j['priority'] as num?)?.toInt() ?? 0,
      );
}

/// ИИ-задача (`processing_jobs`, `GET /tasks/{id}`).
class AiTask {
  AiTask({required this.id, required this.status, this.result, this.error});
  final String id;
  final TaskStatus status;
  final dynamic result;
  final String? error;

  factory AiTask.fromJson(Map<String, dynamic> j) => AiTask(
        id: (j['task_id'] ?? j['id']) as String,
        status: TaskStatus.fromCode(j['status'] as String?),
        result: j['result'],
        error: j['error'] as String?,
      );
}

/// Параметры для `POST /outfits/generate`.
class OutfitRequest {
  OutfitRequest({
    required this.occasion,
    required this.season,
    this.description,
    this.atmosphere,
    this.itemIds = const [],
    this.instructions,
    this.useColorType = true,
    this.useKibbe = true,
  });

  final Occasion occasion;
  final Season season;
  final String? description;
  final Atmosphere? atmosphere;
  final List<String> itemIds;
  final String? instructions;
  final bool useColorType;
  final bool useKibbe;

  Map<String, dynamic> toJson() => {
        'occasion': occasion.code,
        'season': season.code,
        // расширения
        'description': description,
        'atmosphere': atmosphere?.code,
        'item_ids': itemIds,
        'instructions': instructions,
        'use_color_type': useColorType,
        'use_kibbe': useKibbe,
      };
}

/// Фото, выбранное пользователем (для multipart/form-data, поле `photo`).
class PickedPhoto {
  PickedPhoto(this.bytes, this.filename);
  final Uint8List bytes;
  final String filename;
}
