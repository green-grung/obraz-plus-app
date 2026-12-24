import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'repository.dart';

/// Реализация поверх FastAPI. Базовый путь `/api/v1`, JSON,
/// фото — multipart/form-data (поле `photo`), авторизация — Bearer.
class ApiRepository implements ObrazRepository {
  ApiRepository({required this.baseUrl, String? token, http.Client? client})
      : _token = (token == null || token.isEmpty) ? null : token,
        _http = client ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  String? _token;
  Future<bool>? _sessionRefresh;

  Uri _u(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  dynamic _decode(http.Response r) {
    if (r.statusCode == 204 || r.body.isEmpty) return null;
    final body = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode >= 400) {
      final detail = body is Map ? (body['detail'] ?? body['error'] ?? r.reasonPhrase) : r.reasonPhrase;
      throw ApiException(r.statusCode, '$detail');
    }
    return body;
  }

  Future<http.Response> _request(Future<http.Response> Function() send, {bool retrySession = true}) async {
    final attemptedToken = _token;
    final response = await send();
    if (response.statusCode == 401 && retrySession && attemptedToken != null) {
      final authenticated = _token != attemptedToken ? _token != null : await restoreSession();
      if (authenticated) return send();
    }
    return response;
  }

  Future<dynamic> _get(String path) async =>
      _decode(await _request(() => _http.get(_u(path), headers: _headers)));

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final result = await _request(() async {
      final req = http.Request(method, _u(path))
        ..headers.addAll(_headers)
        ..headers['Content-Type'] = 'application/json';
      if (body != null) req.body = jsonEncode(body);
      return http.Response.fromStream(await _http.send(req));
    }, retrySession: !path.startsWith('/auth/'));
    return _decode(result);
  }

  Future<http.Response> _uploadBytes(String path, PickedPhoto photo, [Map<String, String> fields = const {}]) => _request(() {
      final req = http.MultipartRequest('POST', _u(path))
        ..headers.addAll(_headers)
        ..fields.addAll(fields)
        ..files.add(http.MultipartFile.fromBytes('photo', photo.bytes, filename: photo.filename));
      final timeout = path == '/appearance/analyze' || path.startsWith('/outfits/')
          ? const Duration(seconds: 155)
          : const Duration(seconds: 30);
      return _http.send(req).then(http.Response.fromStream).timeout(timeout);
    });

  Future<dynamic> _upload(String path, PickedPhoto photo, [Map<String, String> fields = const {}]) async =>
      _decode(await _uploadBytes(path, photo, fields));

  // --- auth ---
  @override
  Future<void> login(String email, String password) async {
    final j = await _send('POST', '/auth/login', {'email': email, 'password': password});
    _token = j['access_token'] as String;
  }

  @override
  Future<bool> register(String email, String password, String name) async {
    final j = await _send('POST', '/auth/register', {'email': email, 'password': password, 'name': name});
    if (j['confirmation_required'] == true) return false;
    _token = j['access_token'] as String;
    return true;
  }

  Future<bool> restoreSession() =>
      _sessionRefresh ??= _restoreSession().whenComplete(() => _sessionRefresh = null);

  Future<bool> _restoreSession() async {
    try {
      final session = await _send('POST', '/auth/session').timeout(const Duration(seconds: 10));
      _token = session['access_token'] as String?;
      return _token != null;
    } on ApiException catch (error) {
      if (error.statusCode != 401) rethrow;
      _token = null;
      return false;
    }
  }

  @override
  Future<void> logout() async {
    if (_sessionRefresh case final pending?) {
      try {
        await pending;
      } catch (_) {
        // The logout request can clear browser cookies even after refresh fails.
      }
    }
    await _send('POST', '/auth/logout');
    _token = null;
  }

  // Расширение контракта: GET/PATCH /users/me.
  @override
  Future<AppUser> me() async => AppUser.fromJson(await _get('/users/me') as Map<String, dynamic>);

  @override
  Future<AppUser> updateMe(Map<String, dynamic> patch) async =>
      AppUser.fromJson(await _send('PATCH', '/users/me', patch) as Map<String, dynamic>);
  @override
  Future<AppUser> uploadAvatar(PickedPhoto photo) async =>
      AppUser.fromJson(await _upload('/users/me/avatar', photo) as Map<String, dynamic>);

  // --- внешность ---
  @override
  Future<AppearanceProfile?> getAppearance() async {
    final j = await _get('/appearance');
    return j == null ? null : AppearanceProfile.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<AiTask> analyzeAppearance(PickedPhoto photo, {bool fullLength = false}) async =>
      AiTask.fromJson(await _upload('/appearance/analyze', photo, {
        'mode': fullLength ? 'kibbe' : 'color',
      }) as Map<String, dynamic>);

  // --- гардероб ---
  @override
  Future<List<ClothingItem>> getWardrobe() async => ((await _get('/wardrobe')) as List)
      .map((e) => ClothingItem.fromJson(e as Map<String, dynamic>))
      .toList();

  @override
  Future<AiTask> uploadClothing(PickedPhoto photo, {bool removeBackground = true, bool backgroundRemoved = false}) async =>
      AiTask.fromJson(await _upload('/wardrobe', photo, {
        'remove_background': '$removeBackground',
        'background_removed': '$backgroundRemoved',
      }) as Map<String, dynamic>);

  @override
  Future<PickedPhoto> cutoutPhoto(PickedPhoto photo) async {
    final result = await _uploadBytes('/photos/cutout', photo);
    if (result.statusCode >= 400) _decode(result);
    return PickedPhoto(result.bodyBytes, 'cutout.png');
  }

  @override
  Future<ClothingItem> updateClothing(String id, Map<String, dynamic> patch) async =>
      ClothingItem.fromJson(await _send('PATCH', '/wardrobe/$id', patch) as Map<String, dynamic>);

  @override
  Future<void> deleteClothing(String id) => _send('DELETE', '/wardrobe/$id');

  // --- образы ---
  @override
  Future<List<Outfit>> getOutfits() async =>
      ((await _get('/outfits')) as List).map((e) => Outfit.fromJson(e as Map<String, dynamic>)).toList();

  @override
  Future<AiTask> generateOutfit(OutfitRequest request) async =>
      AiTask.fromJson(await _send('POST', '/outfits/generate', request.toJson()) as Map<String, dynamic>);

  @override
  Future<Outfit> createOutfit(Outfit draft, {PickedPhoto? photo}) async {
    final outfit = Outfit.fromJson(await _send('POST', '/outfits', draft.toPatch()) as Map<String, dynamic>);
    return photo != null ? uploadOutfitPhoto(outfit.id, photo) : outfit;
  }

  @override
  Future<Outfit> uploadOutfitPhoto(String id, PickedPhoto photo) async =>
      Outfit.fromJson(await _upload('/outfits/$id/photo', photo) as Map<String, dynamic>);

  @override
  Future<Outfit> updateOutfit(String id, Map<String, dynamic> patch) async =>
      Outfit.fromJson(await _send('PATCH', '/outfits/$id', patch) as Map<String, dynamic>);

  @override
  Future<void> deleteOutfit(String id) => _send('DELETE', '/outfits/$id');

  // --- рекомендации ---
  @override
  Future<AiTask> generateRecommendations() async =>
      AiTask.fromJson(await _send('POST', '/recommendations/generate') as Map<String, dynamic>);

  @override
  Future<List<Recommendation>> getRecommendations() async => ((await _get('/recommendations')) as List)
      .map((e) => Recommendation.fromJson(e as Map<String, dynamic>))
      .toList();

  // --- задачи ---
  @override
  Future<AiTask> getTask(String id) async => AiTask.fromJson(await _get('/tasks/$id') as Map<String, dynamic>);
}
