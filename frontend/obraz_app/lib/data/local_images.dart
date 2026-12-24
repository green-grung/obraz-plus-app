import 'dart:typed_data';

/// Хранилище фото, выбранных пользователем, пока нет сервера/S3.
/// Mock-репозиторий отдаёт для них image_url вида `mem://<id>`.
class LocalImages {
  LocalImages._();
  static final _store = <String, Uint8List>{};
  static int _seq = 0;

  static String put(List<int> bytes) {
    final id = 'img${++_seq}';
    _store[id] = Uint8List.fromList(bytes);
    return 'mem://$id';
  }

  static Uint8List? get(String url) => _store[url.replaceFirst('mem://', '')];
}
