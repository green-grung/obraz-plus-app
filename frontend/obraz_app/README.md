# Образ+

Мобильное приложение (Flutter): ИИ-стилист и гардероб по цветотипу и типу внешности по Кибби.
Вёрстка повторяет макеты из `../Reference`, бэкенд пока заменён mock-данными. О стыковке с FastAPI см. [INTEGRATION.md](INTEGRATION.md).

## Запуск

Нужен Flutter 3.50+ (в этом Flutter Material подключается из пакета `material_ui`).

```
flutter pub get
flutter run                 # телефон / эмулятор
flutter run -d chrome       # в браузере (рамка телефона 393 pt)
```

Экран ошибки удаления фона: `--dart-define=MOCK_FAIL_BG=true` (каждая первая попытка падает).

## Структура

```
lib/
  main.dart               тема, рамка телефона, выбор mock / API
  config.dart             --dart-define настройки
  models/                 модели = JSON-контракт API (snake_case)
  data/
    repository.dart       интерфейс бэкенда + опрос ИИ-задач
    api_repository.dart   FastAPI /api/v1 (http, multipart, Bearer)
    mock_repository.dart  данные в памяти, имитация ИИ-задач
    style_catalog.dart    тексты цветотипов и типов по Кибби
  state/app_state.dart    ChangeNotifier (provider)
  screens/                экраны из макетов
  widgets/                общие компоненты, цветок-логотип, манекен, навигация
assets/
  brand/logo.svg          логотип
  mock/                   картинки для mock-данных (вырезаны из макетов)
```

## Логотип

`assets/brand/logo.svg` (копия: `../logo.svg`, а также `web/favicon.svg`). В исходном экспорте из Figma обводка
сделана через `<mask>` + `<use>`, а flutter_svg и часть рендереров такое не поддерживают. Поэтому файл
пересобран без маски с тем же результатом: сначала обводка 24px `#CF7482`, поверх неё заливка `#F8CFD8`,
снаружи остаются те же 12px. В коде тот же контур рисует виджет `Flower` (палитра, нижняя
панель, иконка «Тип фигуры»).
