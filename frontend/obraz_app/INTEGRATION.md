# Образ+ — стыковка фронта с бэком

Фронт ходит в бэкенд только через `lib/data/repository.dart` (`ObrazRepository`).
Сейчас работает `MockRepository`; `ApiRepository` уже реализует контракт из «Образ+ БД.docx».

```
flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1 --dart-define=API_TOKEN=<jwt>
```

(`10.0.2.2` — это localhost хоста из Android-эмулятора; для web/iOS-симулятора — `localhost`.)

## Что уже по контракту

| Экран | Вызов |
|---|---|
| Главная: цветотип / Кибби | `GET /appearance`, `POST /appearance/analyze` (photo) → задача |
| Гардероб | `GET /wardrobe` |
| Добавить вещь, шаг 1 «Удаляем фон» | `POST /wardrobe` (multipart `photo`) → `202 {task_id}` → опрос `GET /tasks/{id}`, `result` = вещь |
| Добавить вещь, шаг 2 / «Редактировать описание» | `PATCH /wardrobe/{id}` |
| Удалить вещь | `DELETE /wardrobe/{id}` → 204 |
| ИИ-стилист | `POST /outfits/generate` → задача, `result` = массив образов; `GET /outfits` |
| Рекомендации | `POST /recommendations/generate`, `GET /recommendations` (в репозитории есть, экрана в макетах нет) |

Опрос задач: `waitForTask()` в `repository.dart` раз в 0,8 с, до `completed`/`failed`, таймаут 2 мин.
Ошибка задачи (`error`) показывается на экране «Не удалось удалить фон» / «Не получилось подобрать».

Категории: `top=1, bottom=2, dress=3, shoes=4, accessory=5, outerwear=6`. Фронт шлёт и `category_id`, и `category`.

## Что фронту нужно сверх текущей схемы

Макеты требуют поля и ручки, которых в схеме пока нет. Фронт их уже шлёт и читает.
Если бэк их не вернёт, всё работает, просто поля останутся пустыми.

**`clothing_items`**: `kind` (тип одежды: «Джемпер»), `material`, `note` (заметка), `created_at`,
`background_removed` (bool). `POST /wardrobe` принимает поле формы `remove_background=false`
для кнопки «Продолжить с исходным фото».

**`outfits`**: в схеме образы есть только у ИИ (через `generation_requests`), а в макетах пользователь собирает их сам. Нужно:
- `POST /outfits`: `{name, item_ids[], occasion, seasons[], tags[], note, favorite}`
- `PATCH /outfits/{id}`: те же поля (+ `image_url: null` — убрать фото), `DELETE /outfits/{id}`
- `POST /outfits/{id}/photo` (multipart `photo`): фото образа целиком
- в ответе: `occasion`, `seasons`, `tags`, `note`, `image_url`, `favorite`, `created_at`, `request_id` (null у ручных)
- `request_id` у `outfits` становится nullable

**`POST /outfits/generate`**: кроме `occasion` + `season` фронт шлёт `occasions[]` (в форме можно выбрать
несколько поводов), `weather` (`hot|warm|cool|cold|freezing`), `description`, `atmosphere`, `item_ids[]`
(«Стилизовать определённую одежду»), `instructions`. Поводы шире контракта: `casual, home, study, formal, date, sport, work, party`.

**`appearance_profiles.palette`**: фронт понимает и массив `["#hex", …]`, и объект
`{"best": [{"hex","name"}], "avoid": [...]}`. Для блока «Лучше избегать» нужен второй вариант.
Тексты описаний (цветотип, черты, правила, ткани) лежат на фронте в `lib/data/style_catalog.dart` и выбираются
по кодам `color_type` / `kibbe_type` (`deep_autumn`, `theatrical_romantic`). Бэку нужно отдавать именно коды.

**`users`**: `GET /users/me`, `PATCH /users/me` (`name`, `nickname`, `email`), `avatar_url`, `subscription` (`basic|plus`).

**Картинки**: `image_url` — обычный http(s) URL (presigned S3). Mock использует `asset://` и `mem://`,
`AppImage` понимает все три схемы.

## Чего нет в макетах (и, соответственно, на фронте)

Экранов входа/регистрации нет: `login()`/`register()` в репозитории есть, токен пока задаётся через `API_TOKEN`.
Нет экрана «Тип фигуры» (кнопка показывает «скоро») и экрана рекомендаций.
Кнопки «Обрезать / Повернуть / Настроить» тоже показывают «скоро»: для них нужна обработка изображения на сервере.
