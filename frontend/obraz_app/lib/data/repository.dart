import 'dart:async';

import '../models/models.dart';

/// Всё, что фронт знает о бэкенде. Две реализации:
///  * [MockRepository] — данные в памяти, пока сервер не готов;
///  * [ApiRepository] — FastAPI по контракту `/api/v1`.
/// Переключение — `--dart-define=USE_MOCK=false` (см. config.dart).
abstract class ObrazRepository {
  // --- auth (POST /auth/register, POST /auth/login) ---
  Future<void> login(String email, String password);
  /// Возвращает false, если перед входом нужно подтвердить почту.
  Future<bool> register(String email, String password, String name);
  Future<void> logout();
  Future<AppUser> me();
  Future<AppUser> updateMe(Map<String, dynamic> patch);
  Future<AppUser> uploadAvatar(PickedPhoto photo);

  // --- внешность ---
  Future<AppearanceProfile?> getAppearance(); // GET /appearance
  Future<AiTask> analyzeAppearance(PickedPhoto photo); // POST /appearance/analyze

  // --- гардероб ---
  Future<List<ClothingItem>> getWardrobe(); // GET /wardrobe
  /// POST /wardrobe (photo) → задача; result — созданная вещь.
  Future<AiTask> uploadClothing(PickedPhoto photo, {bool removeBackground = true, bool backgroundRemoved = false});
  Future<PickedPhoto> cutoutPhoto(PickedPhoto photo);
  Future<ClothingItem> updateClothing(String id, Map<String, dynamic> patch); // PATCH /wardrobe/{id}
  Future<void> deleteClothing(String id); // DELETE /wardrobe/{id}

  // --- образы ---
  Future<List<Outfit>> getOutfits(); // GET /outfits
  Future<AiTask> generateOutfit(OutfitRequest request); // POST /outfits/generate
  /// Ручное создание образа. Расширение контракта: POST /outfits.
  Future<Outfit> createOutfit(Outfit draft, {PickedPhoto? photo});
  Future<Outfit> updateOutfit(String id, Map<String, dynamic> patch); // PATCH /outfits/{id}
  Future<void> deleteOutfit(String id); // DELETE /outfits/{id}
  /// Фото образа целиком. Расширение: POST /outfits/{id}/photo.
  Future<Outfit> uploadOutfitPhoto(String id, PickedPhoto photo);

  // --- рекомендации ---
  Future<AiTask> generateRecommendations(); // POST /recommendations/generate
  Future<List<Recommendation>> getRecommendations(); // GET /recommendations

  // --- задачи ---
  Future<AiTask> getTask(String id); // GET /tasks/{id}
}

/// Опрос `GET /tasks/{id}` до completed / failed.
Future<AiTask> waitForTask(
  ObrazRepository repo,
  AiTask task, {
  Duration interval = const Duration(milliseconds: 800),
  Duration timeout = const Duration(minutes: 2),
  bool Function()? isCancelled,
}) async {
  final deadline = DateTime.now().add(timeout);
  var current = task;
  while (!current.status.isFinal) {
    if (isCancelled?.call() ?? false) throw const TaskCancelled();
    if (DateTime.now().isAfter(deadline)) {
      return AiTask(id: task.id, status: TaskStatus.failed, error: 'Превышено время ожидания');
    }
    await Future<void>.delayed(interval);
    current = await repo.getTask(task.id);
  }
  return current;
}

class TaskCancelled implements Exception {
  const TaskCancelled();
}

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;
  @override
  String toString() => 'ApiException($statusCode): $message';
}
