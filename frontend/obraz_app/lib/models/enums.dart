// Справочники. `code` — значение, которое ходит в API (см. «Образ+ БД.docx»),
// `label` — подпись в интерфейсе.

/// Категории вещей. Коды и id совпадают с таблицей `categories`.
enum ClothingCategory {
  top(1, 'top', 'Верх'),
  bottom(2, 'bottom', 'Низ'),
  dress(3, 'dress', 'Цельное'),
  shoes(4, 'shoes', 'Обувь'),
  accessory(5, 'accessory', 'Аксессуары'),
  outerwear(6, 'outerwear', 'Верхняя одежда');

  const ClothingCategory(this.id, this.code, this.label);
  final int id;
  final String code;
  final String label;

  static ClothingCategory fromCode(String? code) =>
      values.firstWhere((c) => c.code == code, orElse: () => ClothingCategory.top);

  static ClothingCategory fromId(int? id) =>
      values.firstWhere((c) => c.id == id, orElse: () => ClothingCategory.top);

  /// Подсказки для поля «Тип одежды» (на бэке это часть name / style_tags).
  List<String> get kinds => switch (this) {
        top => ['Футболка', 'Топ', 'Рубашка', 'Блузка', 'Джемпер', 'Свитшот', 'Лонгслив', 'Бомбер'],
        bottom => ['Джинсы', 'Брюки', 'Юбка', 'Шорты', 'Леггинсы'],
        dress => ['Платье', 'Комбинезон', 'Сарафан'],
        shoes => ['Кроссовки', 'Туфли', 'Ботинки', 'Сапоги', 'Сандалии'],
        accessory => ['Сумка', 'Ремень', 'Шарф', 'Украшение', 'Головной убор', 'Бусы', 'Колье', 'Серьги', 'Очки', 'Браслет', 'Часы'],
        outerwear => ['Куртка', 'Пальто', 'Тренч', 'Парка', 'Жакет', 'Пуховик'],
      };
}

enum Season {
  spring('spring', 'Весна'),
  summer('summer', 'Лето'),
  autumn('autumn', 'Осень'),
  winter('winter', 'Зима');

  const Season(this.code, this.label);
  final String code;
  final String label;

  static Season? fromCode(String code) {
    for (final s in values) {
      if (s.code == code) return s;
    }
    return null;
  }

  static String joinLabels(Iterable<Season> seasons) {
    final sorted = seasons.toList()..sort((a, b) => a.index.compareTo(b.index));
    return sorted.map((s) => s.label).join(' · ');
  }
}

/// Поводы. Первые четыре есть в контракте API (work, casual, date, formal),
/// остальные — расширение из макета, бэкенду нужно их принять.
enum Occasion {
  casual('casual', 'Повседневное'),
  home('home', 'Дом'),
  study('study', 'Учёба'),
  formal('formal', 'Официальное'),
  date('date', 'Свидание'),
  sport('sport', 'Спорт'),
  work('work', 'Работа'),
  party('party', 'Вечеринка');

  const Occasion(this.code, this.label);
  final String code;
  final String label;

  static Occasion? fromCode(String? code) {
    for (final o in values) {
      if (o.code == code) return o;
    }
    return null;
  }
}

/// Погода из формы ИИ-стилиста. В API уходит как `weather` + производный `season`.
enum Weather {
  hot('hot', 'Жарко (+20° и выше)', Season.summer),
  warm('warm', 'Тепло (+10°...+20°)', Season.spring),
  cool('cool', 'Прохладно (0°...+10°)', Season.autumn),
  cold('cold', 'Холодно (0° ... -15°)', Season.winter),
  freezing('freezing', 'Очень холодно (-15° и ниже)', Season.winter);

  const Weather(this.code, this.label, this.season);
  final String code;
  final String label;
  final Season season;
}

enum Atmosphere {
  minimal('minimal', 'минималистичная'),
  romantic('romantic', 'романтичная'),
  bold('bold', 'смелая'),
  classic('classic', 'классическая'),
  cozy('cozy', 'уютная');

  const Atmosphere(this.code, this.label);
  final String code;
  final String label;
}

/// Статусы ИИ-задачи (`GET /tasks/{id}`).
enum TaskStatus {
  pending,
  processing,
  completed,
  failed;

  static TaskStatus fromCode(String? code) =>
      values.firstWhere((s) => s.name == code, orElse: () => TaskStatus.pending);

  bool get isFinal => this == completed || this == failed;
}

/// Именованные цвета для поля «Цвет» (color_name + color_hex).
class NamedColor {
  const NamedColor(this.name, this.hex);
  final String name;
  final String hex;

  static const all = <NamedColor>[
    NamedColor('Белый', '#FFFFFF'),
    NamedColor('Молочный', '#F3EBDD'),
    NamedColor('Бежевый', '#D9C3A5'),
    NamedColor('Серый', '#9E9AA3'),
    NamedColor('Чёрный', '#222222'),
    NamedColor('Коричневый', '#6B4632'),
    NamedColor('Розовый', '#F2B8C2'),
    NamedColor('Пудровый', '#E9B9A6'),
    NamedColor('Красный', '#B3263A'),
    NamedColor('Бордовый', '#86394B'),
    NamedColor('Оранжевый', '#D9822B'),
    NamedColor('Жёлтый', '#E8C547'),
    NamedColor('Зелёный', '#6E8B63'),
    NamedColor('Мятный', '#7DB99A'),
    NamedColor('Оливковый', '#7A7A3A'),
    NamedColor('Голубой', '#8DB3D9'),
    NamedColor('Синий', '#2F4F8C'),
    NamedColor('Джинсовый', '#5D7FA8'),
    NamedColor('Фиолетовый', '#7B5A9C'),
  ];

  static NamedColor? byName(String? name) {
    for (final c in all) {
      if (c.name == name) return c;
    }
    return null;
  }
}

const materials = <String>[
  'Хлопок', 'Шерсть', 'Кашемир', 'Лён', 'Шёлк', 'Деним', 'Кожа', 'Замша',
  'Вискоза', 'Полиэстер', 'Трикотаж', 'Бархат', 'Твид', 'Синтетика',
];
