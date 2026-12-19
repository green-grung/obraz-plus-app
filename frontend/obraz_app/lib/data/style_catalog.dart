// Изображения для справочников и тексты для демонстрационного профиля.

import '../models/models.dart';

class Fabric {
  const Fabric(this.label, this.image);
  final String label;
  final String image; // asset://...
}

class StyleTip {
  const StyleTip({required this.title, required this.text, this.bullets = const [], this.fabrics = const []});
  final String title;
  final String text;
  final List<String> bullets;
  final List<Fabric> fabrics;
}

class ColorTypeInfo {
  const ColorTypeInfo({
    required this.shortTitle,
    required this.title,
    required this.description,
    required this.avoidAccent,
    required this.avoidRest,
    required this.tips,
  });
  final String shortTitle; // «глубокая осень» на главной
  final String title; // «Глубокая (тёмная) осень»
  final String description;
  final String avoidAccent;
  final String avoidRest;
  final List<StyleTip> tips;
}

class KibbeInfo {
  const KibbeInfo({
    required this.shortTitle,
    required this.title,
    required this.description,
    required this.traits,
    required this.rules,
    required this.collage,
  });
  final String shortTitle;
  final String title;
  final String description;
  final List<String> traits;
  final List<StyleTip> rules;
  final List<String> collage;
}

const _f = 'asset://assets/mock/fabrics';

const _fabricsByName = <(String, String, String)>[
  ('атлас', 'атлас', 'satin_crepe'),
  ('креп', 'креп', 'satin_crepe'),
  ('бархат', 'бархат', 'velvet'),
  ('вискоз', 'вискоза', 'viscose'),
  ('габардин', 'габардин', 'gabardine'),
  ('деним', 'деним', 'denim'),
  ('замш', 'замша', 'suede_leather'),
  ('кож[аиуеой]', 'кожа', 'suede_leather'),
  ('кашемир', 'кашемир', 'cashmere_knit'),
  ('трикотаж', 'трикотаж', 'cashmere_knit'),
  ('кружев', 'кружево', 'lace'),
  ('л[её]н|льн', 'лён', 'linen'),
  ('поплин', 'поплин', 'poplin'),
  ('твид', 'твид', 'tweed'),
  ('хлоп', 'хлопок', 'cotton'),
  ('ш[её]лк|ш[её]лоч', 'шёлк', 'silk'),
  ('шерст', 'шерсть', 'wool_angora'),
  ('ангор', 'ангора', 'wool_angora'),
  ('шифон', 'шифон', 'chiffon'),
];

List<Fabric> _fabricsFor(String advice) {
  final matches = <(int, Fabric)>[];
  for (final (pattern, label, file) in _fabricsByName) {
    final match = RegExp(pattern, caseSensitive: false).firstMatch(advice);
    if (match != null) matches.add((match.start, Fabric(label, '$_f/$file.jpg')));
  }
  matches.sort((first, second) => first.$1.compareTo(second.$1));
  final images = <String>{};
  return [for (final (_, fabric) in matches) if (images.add(fabric.image)) fabric];
}

const colorTypes = <String, ColorTypeInfo>{
  'deep_autumn': ColorTypeInfo(
    shortTitle: 'глубокая осень',
    title: 'Глубокая (тёмная) осень',
    description: 'Темный, нейтрально-теплый колорит. Это значит, что краски палитры в первую очередь '
        'затененные. Лучшие оттенки: глубокие, насыщенные тона',
    avoidAccent: '«Глубокой осени» вредят цвета, в которых много белого и синего пигментов',
    avoidRest: '. Вещь такого цвета лучше носить подальше от лица (брюки, юбки, обувь) '
        'и уравновешивать тёплым верхом.',
    tips: [
      StyleTip(
        title: 'Ткани',
        text: 'Палитра максимально раскрывается на плотных и фактурных материалах\nИдеально подойдут:',
        fabrics: [
          Fabric('замша / кожа', '$_f/suede_leather.jpg'),
          Fabric('твид', '$_f/tweed.jpg'),
          Fabric('шерсть', '$_f/wool_angora.jpg'),
          Fabric('кашемир', '$_f/cashmere_knit.jpg'),
        ],
      ),
      StyleTip(
        title: 'Аксессуары',
        text: 'Лучше всего смотрятся украшения из состаренного и жёлтого золота, бронзы, меди и латуни',
      ),
    ],
  ),
};

const _c = 'asset://assets/mock/collage';

const _collageSizes = {
  'dramatic': 7,
  'soft_dramatic': 7,
  'flamboyant_natural': 7,
  'natural': 7,
  'soft_natural': 7,
  'dramatic_classic': 7,
  'classic': 7,
  'soft_classic': 7,
  'flamboyant_gamine': 7,
  'gamine': 8,
  'soft_gamine': 7,
  'romantic': 7,
};

const kibbeTypes = <String, KibbeInfo>{
  'theatrical_romantic': KibbeInfo(
    shortTitle: 'театральный романтик',
    title: 'Театральный романтик',
    description: 'Сочетание выраженной женственной мягкости (инь) с лёгкой, изящной драматической '
        'заострённостью (ян). Дэвид Кибби называет этот архетип «роковой женщиной» (Femme Fatale Chic): '
        'в отличие от чистого Романтика, здесь к округлым линиям добавляется лёгкая скульптурность '
        'и хрупкая острота черт.',
    traits: [
      'Костная структура небольшая и деликатная, но с лёгкой «остротой» в отдельных зонах: это могут '
          'быть чуть заострённые плечи, выраженные скулы, тонкий нос или аккуратный подбородок.',
      'Крупные, выразительные, притягательные глаза, пухлые чувственные губы и мягкие щёки в сочетании '
          'с более точёным костным каркасом (очерченными скулами и линией челюсти).',
      'Рост миниатюрный или средний (обычно до 165 см). Телосложение компактное, изящное и женственное, '
          'с выраженным перепадом между талией и бёдрами («песочные часы»).',
    ],
    rules: [
      StyleTip(
        title: 'Силуэт',
        text: 'чётко очерченный, повторяющий изгибы тела, с обязательным акцентом на талии\nИдеально подойдут:',
        bullets: ['платье-футляр', 'юбка-карандаш', 'укороченный приталенный жакет', 'зауженные брюки с высокой талией'],
      ),
      StyleTip(
        title: 'Ткани',
        text: 'струящиеся, пластичные и визуально «роскошные», с мягким блеском\nИдеально подойдут:',
        fabrics: [
          Fabric('шёлк', '$_f/silk.jpg'),
          Fabric('шифон', '$_f/chiffon.jpg'),
          Fabric('кружево', '$_f/lace.jpg'),
          Fabric('бархат', '$_f/velvet.jpg'),
          Fabric('кашемир', '$_f/cashmere_knit.jpg'),
        ],
      ),
      StyleTip(
        title: 'Аксессуары',
        text: 'изящные, сложные и блестящие\nИдеально подойдут:',
        bullets: [
          'длинные висячие серьги с камнями, тонкие колье, изысканные заколки',
          'маленькие клатчи, сумочки с фурнитурой',
          'обувь с острым или миндалевидным мысом на тонком каблуке',
        ],
      ),
      StyleTip(
        title: 'Детали',
        text: 'глубокие или фигурные вырезы («сердечко», декольте с драпировкой, открытые плечи, '
            'V-образный вырез), сборка, рюши, кружевная отделка, вышивка, баска и тонкие пояса',
      ),
    ],
    collage: [
      '$_c/theatrical_romantic_01.jpg', '$_c/theatrical_romantic_02.jpg',
      '$_c/theatrical_romantic_03.jpg', '$_c/theatrical_romantic_04.jpg',
      '$_c/theatrical_romantic_05.jpg', '$_c/theatrical_romantic_06.jpg',
      '$_c/theatrical_romantic_07.jpg', '$_c/theatrical_romantic_08.jpg',
    ],
  ),
};

ColorTypeInfo? colorTypeInfo(AppearanceProfile? profile) {
  final original = colorTypes[profile?.colorType];
  final data = profile?.colorDetails;
  if (data == null) return original;
  final title = data['title'] as String;
  final fabricAdvice = data['fabric_advice'] as String;
  return ColorTypeInfo(
    shortTitle: original?.shortTitle ?? title.toLowerCase(),
    title: title,
    description: data['description'] as String,
    avoidAccent: data['avoid_advice'] as String,
    avoidRest: '',
    tips: [
      StyleTip(title: 'Ткани', text: fabricAdvice, fabrics: _fabricsFor(fabricAdvice)),
      StyleTip(title: 'Аксессуары', text: data['accessory_advice'] as String),
    ],
  );
}

KibbeInfo? kibbeTypeInfo(AppearanceProfile? profile) {
  final original = kibbeTypes[profile?.kibbeType];
  final code = profile?.kibbeType;
  final data = profile?.kibbeDetails;
  if (original != null || data == null) return original;
  final title = data['title'] as String;
  final rules = data['rules'] as Map<String, dynamic>;
  const labels = {'silhouette': 'Силуэт', 'fabrics': 'Ткани', 'accessories': 'Аксессуары', 'details': 'Детали'};
  return KibbeInfo(
    shortTitle: title.toLowerCase(),
    title: title,
    description: data['description'] as String,
    traits: (data['traits'] as List).cast<String>(),
    rules: [
      for (final (key, label) in labels.entries.map((entry) => (entry.key, entry.value)))
        if (rules[key] case final String rule)
          StyleTip(
            title: label,
            text: rule.replaceAll('● ', '\n• '),
            fabrics: key == 'fabrics' ? _fabricsFor(rule) : const [],
          ),
    ],
    collage: [
      for (var i = 1; i <= (_collageSizes[code] ?? 0); i++)
        '$_c/${code}_${i.toString().padLeft(2, '0')}.jpg',
    ],
  );
}
