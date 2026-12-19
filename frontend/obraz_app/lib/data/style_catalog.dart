// Тексты для экранов «Цветотип» и «Тип по Кибби». Бэкенд отдаёт только коды
// (`color_type`, `kibbe_type`) и палитру; описания живут на фронте и
// выбираются по коду. Новый тип — новая запись в map.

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
          Fabric('замша', '$_f/suede.png'),
          Fabric('кожа', '$_f/leather.png'),
          Fabric('твид', '$_f/tweed.png'),
          Fabric('шерсть', '$_f/wool.png'),
          Fabric('кашемир', '$_f/cashmere.png'),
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
          Fabric('шёлк', '$_f/silk.png'),
          Fabric('шифон', '$_f/chiffon.png'),
          Fabric('кружево', '$_f/lace.png'),
          Fabric('бархат', '$_f/velvet.png'),
          Fabric('кашемир', '$_f/cashmere2.png'),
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
    collage: ['$_c/c1.jpg', '$_c/c2.jpg', '$_c/c3.jpg', '$_c/c4.jpg', '$_c/c5.jpg', '$_c/c6.jpg', '$_c/c7.jpg'],
  ),
};

ColorTypeInfo? colorTypeInfo(AppearanceProfile? profile) {
  final original = colorTypes[profile?.colorType];
  final data = profile?.colorDetails;
  if (data == null) return original;
  final title = data['title'] as String;
  return ColorTypeInfo(
    shortTitle: original?.shortTitle ?? title.toLowerCase(),
    title: title,
    description: data['description'] as String,
    avoidAccent: data['avoid_advice'] as String,
    avoidRest: '',
    tips: [
      StyleTip(title: 'Ткани', text: data['fabric_advice'] as String,
          fabrics: original?.tips.first.fabrics ?? const []),
      StyleTip(title: 'Аксессуары', text: data['accessory_advice'] as String),
    ],
  );
}

KibbeInfo? kibbeTypeInfo(AppearanceProfile? profile) {
  final original = kibbeTypes[profile?.kibbeType];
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
          StyleTip(title: label, text: rule.replaceAll('● ', '\n• ')),
    ],
    collage: const [],
  );
}
