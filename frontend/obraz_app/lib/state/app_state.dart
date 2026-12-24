import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/painting.dart' show PaintingBinding;

import '../data/repository.dart';
import '../models/models.dart';

class ToastData {
  ToastData(this.title, this.subtitle);
  final String title;
  final String? subtitle;
}

/// Общее состояние: пользователь, профиль внешности, гардероб, образы.
class AppState extends ChangeNotifier {
  AppState(this.repo);

  final ObrazRepository repo;

  AppUser? user;
  AppearanceProfile? profile;
  List<ClothingItem> items = [];
  List<Outfit> outfits = [];
  bool ready = false;
  String? error;
  bool notifications = true;

  ToastData? toast;
  Timer? _toastTimer;

  Future<void> bootstrap() async {
    try {
      final results = await Future.wait([repo.me(), repo.getAppearance(), repo.getWardrobe(), repo.getOutfits()]);
      user = results[0] as AppUser;
      profile = results[1] as AppearanceProfile?;
      items = results[2] as List<ClothingItem>;
      outfits = results[3] as List<Outfit>;
      error = null;
    } catch (e) {
      error = '$e';
    }
    ready = true;
    notifyListeners();
  }

  // --- авторизация: репозиторий сохраняет токен, затем грузим данные ---
  Future<void> login(String email, String password) async {
    await repo.login(email, password);
    await bootstrap();
  }

  Future<bool> register(String name, String email, String password) async {
    final active = await repo.register(email, password, name);
    if (active) await bootstrap();
    return active;
  }

  /// Забывает токен и очищает данные прошлого пользователя.
  Future<void> logout() async {
    await repo.logout();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    user = null;
    profile = null;
    items = [];
    outfits = [];
    ready = false;
    error = null;
    toast = null;
    _toastTimer?.cancel();
    notifyListeners();
  }

  void showToast(String title, [String? subtitle]) {
    toast = ToastData(title, subtitle);
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      toast = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void setNotifications(bool v) {
    notifications = v;
    notifyListeners();
  }

  Future<void> updateUser(Map<String, dynamic> patch) async {
    user = await repo.updateMe(patch);
    notifyListeners();
  }

  Future<void> updateAvatar(PickedPhoto photo) async {
    user = await repo.uploadAvatar(photo);
    notifyListeners();
  }

  // --- внешность ---
  Future<AiTask> analyzeAppearance(PickedPhoto photo, {bool fullLength = false}) async {
    final done = await waitForTask(repo, await repo.analyzeAppearance(photo, fullLength: fullLength));
    if (done.status == TaskStatus.completed) {
      profile = await repo.getAppearance();
      notifyListeners();
    }
    return done;
  }

  // --- гардероб ---
  Future<void> refreshWardrobe() async {
    items = await repo.getWardrobe();
    notifyListeners();
  }

  /// Загружает фото и ждёт, пока ИИ удалит фон. Возвращает созданную вещь
  /// (черновик) или бросает исключение с текстом ошибки.
  Future<ClothingItem> uploadClothing(PickedPhoto photo,
      {bool removeBackground = true, bool backgroundRemoved = false, bool Function()? isCancelled}) async {
    final task = await repo.uploadClothing(photo, removeBackground: removeBackground, backgroundRemoved: backgroundRemoved);
    final done = await waitForTask(repo, task, isCancelled: isCancelled);
    if (done.status == TaskStatus.failed) throw done.error ?? 'Ошибка обработки';
    return ClothingItem.fromJson(done.result as Map<String, dynamic>);
  }

  Future<ClothingItem> saveClothing(ClothingItem item, {String? replacePhotoFor}) async {
    final saved = await repo.updateClothing(replacePhotoFor ?? item.id, {
      ...item.toPatch(),
      if (replacePhotoFor != null) 'replacement_id': item.id,
    });
    await Future.wait([refreshWardrobe(), refreshOutfits()]);
    return saved;
  }

  Future<void> deleteClothing(String id, {bool silent = false}) async {
    await repo.deleteClothing(id);
    if (!silent) await Future.wait([refreshWardrobe(), refreshOutfits()]);
  }

  ClothingItem? itemById(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  // --- образы ---
  Future<void> refreshOutfits() async {
    outfits = await repo.getOutfits();
    notifyListeners();
  }

  Outfit? outfitById(String id) {
    for (final o in outfits) {
      if (o.id == id) return o;
    }
    return null;
  }

  Future<Outfit> createOutfit(Outfit draft, {PickedPhoto? photo}) async {
    final o = await repo.createOutfit(draft, photo: photo);
    await refreshOutfits();
    return o;
  }

  Future<Outfit> updateOutfit(Outfit o, {PickedPhoto? photo, bool removePhoto = false}) async {
    var updated = await repo.updateOutfit(o.id, {...o.toPatch(), if (removePhoto) 'image_url': null});
    if (photo != null) updated = await repo.uploadOutfitPhoto(o.id, photo);
    await refreshOutfits();
    return updated;
  }

  Future<void> deleteOutfit(String id) async {
    await repo.deleteOutfit(id);
    await refreshOutfits();
  }

  Future<void> toggleFavorite(Outfit o) async {
    o.favorite = !o.favorite;
    notifyListeners();
    await updateOutfit(o);
  }

  /// ИИ-стилист: создаёт задачу и ждёт результат (массив образов).
  Future<List<Outfit>> generateOutfits(OutfitRequest req, {bool Function()? isCancelled}) async {
    final done = await waitForTask(repo, await repo.generateOutfit(req), isCancelled: isCancelled);
    if (done.status == TaskStatus.failed) throw done.error ?? 'Не удалось подобрать наряд';
    return (done.result as List).map((e) => Outfit.fromJson(e as Map<String, dynamic>)).toList();
  }
}
