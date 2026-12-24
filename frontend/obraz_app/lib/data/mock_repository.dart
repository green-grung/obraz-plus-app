import 'dart:async';
import 'dart:math';

import '../config.dart';
import '../models/models.dart';
import 'local_images.dart';
import 'repository.dart';

/// Данные в памяти с теми же полями, что у API. ИИ-задачи имитируются:
/// задача висит в `processing` пару секунд, потом `completed` / `failed`.
class MockRepository implements ObrazRepository {
  MockRepository({this.latency = const Duration(milliseconds: 250)}) {
    _items.addAll(_seedItems().map(ClothingItem.fromJson));
    _outfits.addAll(_seedOutfits());
  }

  final Duration latency;
  final _rnd = Random();
  final _items = <ClothingItem>[];
  final _outfits = <Outfit>[];
  final _tasks = <String, _MockTask>{};
  final _appearancePhotos = <bool, DateTime>{};
  int _bgAttempts = 0;

  AppUser _user = AppUser(
    id: 'u-1',
    email: 'madina@example.com',
    name: 'Мадина',
    nickname: null,
    avatarUrl: 'asset://assets/mock/avatar/madina.png',
  );

  AppearanceProfile? _profile = AppearanceProfile(
    colorType: 'deep_autumn',
    kibbeType: 'theatrical_romantic',
    palette: const [
      PaletteColor('#F3E3A9', 'Ванильный'),
      PaletteColor('#C49A6C', 'Карамель'),
      PaletteColor('#5E1616', 'Тёмная вишня'),
      PaletteColor('#363636', 'Графит'),
      PaletteColor('#A0432A', 'Ржавчина'),
      PaletteColor('#C8891F', 'Горчица'),
      PaletteColor('#3D261A', 'Шоколад'),
      PaletteColor('#4D5520', 'Олива'),
      PaletteColor('#154734', 'Еловый'),
      PaletteColor('#1C2541', 'Тёмно-синий'),
    ],
    avoidPalette: const [
      PaletteColor('#D3E6F5', 'Ледяной голубой'),
      PaletteColor('#FF1493', 'Фуксия'),
      PaletteColor('#FFFFFF', 'Белый'),
      PaletteColor('#C0C4CC', 'Холодный серый'),
    ],
    silhouetteTips: 'Чёткий силуэт с акцентом на талии',
  );

  String _id(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_rnd.nextInt(9999)}';

  Future<T> _later<T>(T Function() f) => Future.delayed(latency, f);

  AiTask _startTask(Duration duration, dynamic Function() produce) {
    final id = _id('task');
    final t = _MockTask(id, DateTime.now().add(duration), produce);
    _tasks[id] = t;
    return AiTask(id: id, status: TaskStatus.pending);
  }

  // --- auth ---
  @override
  Future<void> login(String email, String password) => _later(() {});

  @override
  Future<void> logout() async {}

  @override
  Future<bool> register(String email, String password, String name) => _later(() {
        _user = AppUser(id: _user.id, email: email, name: name, avatarUrl: _user.avatarUrl);
        return true;
      });

  @override
  Future<AppUser> me() => _later(() => _user);

  @override
  Future<AppUser> updateMe(Map<String, dynamic> patch) => _later(() {
        _user = AppUser.fromJson({..._user.toJson(), ...patch});
        return _user;
      });
  @override
  Future<AppUser> uploadAvatar(PickedPhoto photo) =>
      updateMe({'avatar_url': LocalImages.put(photo.bytes)});

  // --- внешность ---
  DateTime get _appearanceClock => DateTime.now().toUtc().add(const Duration(hours: 5));

  bool _appearancePhotoUsed(bool fullLength) {
    final uploaded = _appearancePhotos[fullLength];
    final now = _appearanceClock;
    return uploaded?.year == now.year && uploaded?.month == now.month;
  }

  @override
  Future<AppearanceProfile?> getAppearance() => _later(() {
        final profile = _profile;
        if (profile == null) return null;
        return AppearanceProfile.fromJson({
          ...profile.toJson(),
          'color_photo_uploaded_this_month': _appearancePhotoUsed(false),
          'kibbe_photo_uploaded_this_month': _appearancePhotoUsed(true),
        });
      });

  @override
  Future<AiTask> analyzeAppearance(PickedPhoto photo, {bool fullLength = false}) => _later(() => _startTask(
        const Duration(seconds: 3),
        () {
          if (_appearancePhotoUsed(fullLength)) {
            throw 'Вы уже загружали фото в этом месяце. Новое фото можно загрузить с первого числа следующего месяца.';
          }
          _profile ??= AppearanceProfile.fromJson(_seedProfileJson);
          _appearancePhotos[fullLength] = _appearanceClock;
          return _profile!.toJson();
        },
      ));

  // --- гардероб ---
  @override
  Future<List<ClothingItem>> getWardrobe() => _later(() => List.of(_items));

  @override
  Future<PickedPhoto> cutoutPhoto(PickedPhoto photo) async => photo;

  @override
  Future<AiTask> uploadClothing(PickedPhoto photo, {bool removeBackground = true, bool backgroundRemoved = false}) => _later(() {
        _bgAttempts++;
        final fail = removeBackground && AppConfig.mockFailBackground && _bgAttempts.isOdd;
        return _startTask(const Duration(milliseconds: 2200), () {
          if (fail) throw 'Не удалось удалить фон';
          final item = ClothingItem(
            id: _id('item'),
            name: '',
            category: ClothingCategory.top,
            imageUrl: LocalImages.put(photo.bytes),
            backgroundRemoved: removeBackground || backgroundRemoved,
            createdAt: DateTime.now(),
          );
          _items.insert(0, item);
          return item.toJson();
        });
      });

  @override
  Future<ClothingItem> updateClothing(String id, Map<String, dynamic> patch) => _later(() {
        final i = _items.indexWhere((e) => e.id == id);
        final replacement = _items.where((item) => item.id == patch['replacement_id']).firstOrNull;
        final updated = ClothingItem.fromJson({
          ..._items[i].toJson(), ...patch,
          if (replacement != null) 'image_url': replacement.imageUrl,
          if (replacement != null) 'background_removed': replacement.backgroundRemoved,
        });
        _items[i] = updated;
        if (replacement != null) _items.removeWhere((item) => item.id == replacement.id);
        for (final o in _outfits) {
          o.items = [for (final it in o.items) it.id == id ? updated : it];
        }
        return updated;
      });

  @override
  Future<void> deleteClothing(String id) => _later(() {
        _items.removeWhere((e) => e.id == id);
        for (final o in _outfits) {
          o.items = o.items.where((it) => it.id != id).toList();
        }
      });

  // --- образы ---
  @override
  Future<List<Outfit>> getOutfits() => _later(() => List.of(_outfits));

  @override
  Future<AiTask> generateOutfit(OutfitRequest request) => _later(() => _startTask(
        const Duration(seconds: 3),
        () {
          final outfit = _pickOutfit(request);
          _outfits.insert(0, outfit);
          return [outfit.toJson()];
        },
      ));

  Outfit _pickOutfit(OutfitRequest r) {
    final season = r.season;
    List<ClothingItem> of(ClothingCategory c) {
      final all = _items.where((i) => i.category == c).toList();
      final fit = all.where((i) => i.seasons.isEmpty || i.seasons.contains(season)).toList();
      return (fit.isNotEmpty ? fit : all)..shuffle(_rnd);
    }

    final chosen = <ClothingItem>[
      ..._items.where((i) => r.itemIds.contains(i.id)),
    ];
    bool has(ClothingCategory c) => chosen.any((i) => i.category == c);
    void add(ClothingCategory c) {
      if (!has(c) && of(c).isNotEmpty) chosen.add(of(c).first);
    }

    final wantsDress = r.occasion == Occasion.date || r.occasion == Occasion.party;
    if (wantsDress && of(ClothingCategory.dress).isNotEmpty && !has(ClothingCategory.top)) {
      add(ClothingCategory.dress);
    } else {
      add(ClothingCategory.top);
      add(ClothingCategory.bottom);
    }
    if (season == Season.autumn || season == Season.winter) add(ClothingCategory.outerwear);
    add(ClothingCategory.shoes);

    final occ = r.occasion;
    return Outfit(
      id: _id('outfit'),
      name: 'Образ: ${occ.label.toLowerCase()}',
      items: chosen,
      explanation: 'Цвета сочетаются с вашей палитрой «глубокая осень», '
          'а силуэт подчёркивает талию — как любит театральный романтик.',
      occasion: occ,
      seasons: {season},
      tags: [if (r.atmosphere != null) r.atmosphere!.label],
      generated: true,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<Outfit> createOutfit(Outfit draft, {PickedPhoto? photo}) => _later(() {
        final o = Outfit.fromJson({
          ...draft.toJson(),
          'id': _id('outfit'),
          'image_url': photo != null ? LocalImages.put(photo.bytes) : draft.imageUrl,
          'created_at': DateTime.now().toIso8601String(),
        });
        _outfits.insert(0, o);
        return o;
      });

  @override
  Future<Outfit> updateOutfit(String id, Map<String, dynamic> patch) => _later(() {
        final i = _outfits.indexWhere((e) => e.id == id);
        final cur = _outfits[i];
        final ids = (patch['item_ids'] as List?)?.cast<String>();
        final updated = Outfit.fromJson({
          ...cur.toJson(),
          ...patch,
          if (ids != null) 'items': _items.where((it) => ids.contains(it.id)).map((it) => it.toJson()).toList(),
        });
        _outfits[i] = updated;
        return updated;
      });

  @override
  Future<Outfit> uploadOutfitPhoto(String id, PickedPhoto photo) =>
      updateOutfit(id, {'image_url': LocalImages.put(photo.bytes)});

  @override
  Future<void> deleteOutfit(String id) => _later(() => _outfits.removeWhere((o) => o.id == id));

  // --- рекомендации ---
  @override
  Future<AiTask> generateRecommendations() => _later(() => _startTask(
        const Duration(seconds: 2),
        () => [
          {'id': 'r1', 'description': 'Замшевая юбка-карандаш цвета карамели', 'reason': 'Подчеркнёт талию и входит в палитру', 'priority': 1},
          {'id': 'r2', 'description': 'Шёлковая блуза с драпировкой', 'reason': 'Мягкий блеск подходит театральному романтику', 'priority': 2},
        ],
      ));

  @override
  Future<List<Recommendation>> getRecommendations() => _later(() => const <Recommendation>[]);

  // --- задачи ---
  @override
  Future<AiTask> getTask(String id) => _later(() {
        final t = _tasks[id];
        if (t == null) return AiTask(id: id, status: TaskStatus.failed, error: 'Задача не найдена');
        if (DateTime.now().isBefore(t.readyAt)) return AiTask(id: id, status: TaskStatus.processing);
        if (t.done == null) {
          try {
            t.done = AiTask(id: id, status: TaskStatus.completed, result: t.produce());
          } catch (e) {
            t.done = AiTask(id: id, status: TaskStatus.failed, error: '$e');
          }
        }
        return t.done!;
      });

  // --- сиды ---
  static const _seedProfileJson = <String, dynamic>{
    'demo': true,
    'color_type': 'deep_autumn',
    'kibbe_type': 'theatrical_romantic',
    'palette': {
      'best': [
        '#F3E5AB', '#C19A6B', '#3B1E1A', '#262626',
        '#2B3B2B', '#A04029', '#C88A1E', '#5E1916', '#005A5B', '#8B4513',
      ],
      'avoid': ['#C0C5CE', '#D6EAF8', '#FF1493', '#FFFFFF'],
    },
    'silhouette_tips': null,
  };

  static List<Map<String, dynamic>> _seedItems() {
    Map<String, dynamic> it(String id, String name, String cat, String img, String color, String hex,
            {String? kind, String? material, List<String> seasons = const [], List<String> tags = const [], String? note, String? date}) =>
        {
          'id': id,
          'name': name,
          'category': cat,
          'image_url': 'asset://assets/mock/clothes/$img.png',
          'color_name': color,
          'color_hex': hex,
          'brand': null,
          'size': null,
          'seasons': seasons,
          'style_tags': tags,
          'kind': kind,
          'material': material,
          'note': note,
          'created_at': date ?? '2026-12-01T12:00:00',
        };
    return [
      it('i-bomber', 'Плиссированный бомбер', 'top', 'bomber', 'Пудровый', '#E9B9A6', kind: 'Бомбер', material: 'Вискоза', seasons: ['spring', 'autumn']),
      it('i-dress', 'Платье на одно плечо', 'dress', 'dress', 'Зелёный', '#6E8B63', kind: 'Платье', material: 'Шёлк', seasons: ['summer'], tags: ['Вечер']),
      it('i-denim', 'Джинсовая куртка', 'outerwear', 'denim_jacket', 'Джинсовый', '#5D7FA8', kind: 'Куртка', material: 'Деним', seasons: ['spring', 'autumn']),
      it('i-tank', 'Топ в рубчик', 'top', 'tank', 'Мятный', '#7DB99A', kind: 'Топ', material: 'Хлопок', seasons: ['summer']),
      it('i-jumper', 'Вязаный джемпер', 'top', 'jumper', 'Серый', '#9E9AA3',
          kind: 'Джемпер', material: 'Шерсть', seasons: ['autumn', 'winter'], tags: ['База', 'На каждый день'],
          note: 'Носить с прямыми джинсами', date: '2026-12-10T18:20:00'),
      it('i-parka', 'Парка', 'outerwear', 'parka', 'Серый', '#C9C7D3', kind: 'Парка', material: 'Синтетика', seasons: ['spring', 'autumn']),
      it('i-jeans', 'Прямые джинсы', 'bottom', 'jeans', 'Джинсовый', '#5D7FA8', kind: 'Джинсы', material: 'Деним', seasons: ['spring', 'summer', 'autumn', 'winter'], tags: ['База']),
      it('i-sneakers', 'Белые кроссовки', 'shoes', 'sneakers', 'Белый', '#FFFFFF', kind: 'Кроссовки', material: 'Кожа', seasons: ['spring', 'summer', 'autumn']),
      it('i-greentop', 'Лонгслив со сборкой', 'top', 'green_top', 'Зелёный', '#6E8B63', kind: 'Лонгслив', material: 'Трикотаж', seasons: ['autumn', 'winter']),
    ];
  }

  List<Outfit> _seedOutfits() {
    ClothingItem by(String id) => _items.firstWhere((i) => i.id == id);
    return [
      Outfit(
        id: 'o-base',
        name: 'Моя база',
        items: [by('i-jeans'), by('i-greentop'), by('i-sneakers')],
        occasion: Occasion.casual,
        seasons: {Season.autumn, Season.winter},
        tags: ['База', 'На каждый день'],
        note: 'Ленивый аутфит на каждый день',
        imageUrl: 'asset://assets/mock/outfits/my_base.png',
        favorite: true,
        createdAt: DateTime(2026, 12, 10),
      ),
      Outfit(
        id: 'o-summer',
        name: 'Лето в городе',
        items: [by('i-tank'), by('i-jeans')],
        occasion: Occasion.casual,
        seasons: {Season.summer},
        tags: ['Лето'],
        createdAt: DateTime(2026, 12, 8),
      ),
      Outfit(
        id: 'o-work',
        name: 'Офис по пятницам',
        items: [by('i-jumper'), by('i-jeans'), by('i-sneakers')],
        occasion: Occasion.work,
        seasons: {Season.autumn, Season.winter},
        createdAt: DateTime(2026, 12, 5),
      ),
    ];
  }
}

class _MockTask {
  _MockTask(this.id, this.readyAt, this.produce);
  final String id;
  final DateTime readyAt;
  final dynamic Function() produce;
  AiTask? done;
}
