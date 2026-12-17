import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'models.dart';

class AlbumStore extends ChangeNotifier {
  final _prefs = SharedPreferencesAsync();
  static const _key = 'albumy.catalog.v1';
  final _uuid = const Uuid();
  List<AlbumPhoto> _photos = [];
  List<AlbumStory> _stories = [];
  List<AlbumPhoto> get photos => List.unmodifiable(_photos);
  List<AlbumStory> get stories => List.unmodifiable(_stories);
  late Directory mediaDir;
  late Directory exportDir;
  bool ready = false;
  String? loadError;
  bool working = false;
  String progress = '';
  Set<String> get assetIds => _photos.map((p) => p.assetId).whereType<String>().toSet();
  Future<void> load() async {
    ready = false;
    loadError = null;
    notifyListeners();
    try {
      final support = await getApplicationSupportDirectory();
      mediaDir = await Directory(p.join(support.path, 'albumy_media')).create(recursive: true);
      final docs = await getApplicationDocumentsDirectory();
      exportDir = await Directory(p.join(docs.path, 'albumy_exports')).create(recursive: true);
      final raw = await _prefs.getString(_key);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        if (m['version'] != 1) throw const FormatException('지원하지 않는 데이터 버전');
        _photos = (m['photos'] as List).map((x) => AlbumPhoto.fromJson(Map<String,dynamic>.from(x as Map))).toList();
        _stories = (m['stories'] as List).map((x) => AlbumStory.fromJson(Map<String,dynamic>.from(x as Map))).toList();
      }
      ready = true;
    } catch (e) {
      loadError = '앨범 정보를 읽지 못했어요. 앱을 삭제하지 말고 다시 시도해 주세요.\n$e';
    }
    notifyListeners();
  }
  Future<void> commit(List<AlbumPhoto> photos, List<AlbumStory> stories) async {
    await _prefs.setString(_key, jsonEncode({
      'version': 1, 'photos': photos.map((x) => x.toJson()).toList(),
      'stories': stories.map((x) => x.toJson()).toList(),
    }));
    _photos = photos;
    _stories = stories;
    notifyListeners();
  }
  void setProgress(String message) {
    progress = message;
    notifyListeners();
  }
  Future<T> task<T>(String label, Future<T> Function() action) async {
    if (!ready || working) throw StateError('다른 작업이 진행 중이에요.');
    working = true;
    setProgress(label);
    try {
      return await action();
    } finally {
      working = false;
      setProgress('');
    }
  }
  File mediaFile(String relative) => File(p.join(mediaDir.path, p.basename(relative)));
  Future<void> _removeQuietly(File file) async {
    try { if (await file.exists()) await file.delete(); } catch (_) { /* metadata already committed */ }
  }
  Future<AlbumPhoto> _copyPhoto({
    required File source, required String sourceName, required DateTime date,
    required String dateSource, String? assetId, Uint8List? preview,
  }) async {
    final id = _uuid.v4();
    final actual = safeExtension(source.path);
    final extension = actual == '.bin' ? safeExtension(sourceName) : actual;
    final file = mediaFile('$id$extension');
    final thumb = mediaFile('$id.preview.jpg');
    try {
      if (await source.length() == 0) throw const FileSystemException('빈 사진 파일');
      await source.copy(file.path);
      final previewName = preview == null || preview.isEmpty ? null : p.basename(thumb.path);
      if (previewName != null) await thumb.writeAsBytes(preview!, flush: true);
      final photo = AlbumPhoto(
        id: id, fileName: p.basename(file.path), previewName: previewName,
        sourceName: p.basename(sourceName), date: date.toLocal(), assetId: assetId,
        dateSource: dateSource,
      );
      await commit([..._photos, photo], [..._stories]);
      return photo;
    } catch (_) {
      await _removeQuietly(file);
      await _removeQuietly(thumb);
      rethrow;
    }
  }
  Future<(int, int)> importAssets(List<AssetEntity> assets) async {
    int count = 0, failed = 0;
    for (var i = 0; i < assets.length; i++) {
      final a = assets[i];
      if (assetIds.contains(a.id)) continue;
      setProgress('사진 가져오는 중 ${i + 1} / ${assets.length}');
      try {
        final source = await a.originFile;
        if (source == null) throw const FileSystemException('원본을 읽을 수 없음');
        Uint8List? preview;
        try {
          preview = await a.thumbnailDataWithSize(const ThumbnailSize(1000, 1000));
        } catch (_) { /* the original is still usable */ }
        String title;
        try { title = await a.titleAsync; } catch (_) { title = p.basename(source.path); }
        final capture = a.createDateTime.toLocal();
        final known = capture.year > 1970 && !capture.isAfter(DateTime.now().add(const Duration(days: 2)));
        await _copyPhoto(source: source, sourceName: title.isEmpty ? p.basename(source.path) : title,
          date: known ? capture : DateTime.now(), dateSource: known ? 'library' : 'import',
          assetId: a.id, preview: preview);
        count++;
      } catch (_) {
        failed++;
      }
    }
    return (count, failed);
  }
  Future<void> importCamera(String path, {DateTime? captured}) async {
    await _copyPhoto(source: File(path), sourceName: p.basename(path),
      date: captured ?? DateTime.now(), dateSource: captured == null ? 'import' : 'camera');
  }
  Future<void> updatePhoto(AlbumPhoto updated) => commit(
    _photos.map((x) => x.id == updated.id ? updated : x).toList(), [..._stories],
  );
  Future<void> bulkEdit(Set<String> ids, {String? place, List<String>? people}) => commit(
    _photos.map((x) => ids.contains(x.id) ? x.copyWith(place: place, people: people) : x).toList(), [..._stories],
  );
  Future<void> deletePhotos(Set<String> ids) async {
    final removed = _photos.where((x) => ids.contains(x.id)).toList();
    await commit(_photos.where((x) => !ids.contains(x.id)).toList(),
      _stories.map((s) => s.withPhotos(s.photoIds.where((id) => !ids.contains(id)).toList())).toList());
    for (final x in removed) {
      await _removeQuietly(mediaFile(x.fileName));
      if (x.previewName != null) await _removeQuietly(mediaFile(x.previewName!));
    }
  }
  Future<void> saveStory({AlbumStory? existing, required String title,
      required String description, required List<String> ids}) {
    final story = AlbumStory(id: existing?.id ?? _uuid.v4(), title: title.trim(),
      description: description.trim(), photoIds: ids.toSet().toList(),
      created: existing?.created ?? DateTime.now());
    return commit([..._photos], [
      ..._stories.where((s) => s.id != story.id), story,
    ]);
  }
  Future<void> deleteStory(String id) => commit([..._photos], _stories.where((s) => s.id != id).toList());
}
