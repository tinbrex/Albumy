import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'models.dart';

String csvCell(Object? value) {
  var s = value?.toString() ?? '';
  // Prevent formulas when the index is opened in spreadsheet applications.
  if (RegExp(r'^\s*[=+\-@\t\r]').hasMatch(s)) s = "'$s";
  return '"${s.replaceAll('"', '""')}"';
}
String html(Object? value) => const HtmlEscape().convert(value?.toString() ?? '');

/// Runs in a separate isolate. Files are copied to the ZIP without image conversion.
Future<String> createExport(Map<String, dynamic> request) async {
  final photos = (request['photos'] as List).map((x) =>
    AlbumPhoto.fromJson(Map<String,dynamic>.from(x as Map))).toList();
  final stories = (request['stories'] as List).map((x) =>
    AlbumStory.fromJson(Map<String,dynamic>.from(x as Map))).toList();
  final base = request['mediaDir'] as String;
  final output = request['output'] as String;
  if (photos.isEmpty) throw StateError('내보낼 사진이 없어요.');
  final entries = dateEntries(photos);
  final map = {for (final e in entries) e.photo.id: e};
  // Preflight: never silently skip a missing photo.
  for (final e in entries) {
    final f = File(p.join(base, p.basename(e.photo.fileName)));
    if (!await f.exists() || await f.length() == 0) {
      throw FileSystemException('원본 파일이 없거나 비어 있어요: ${e.photo.sourceName}');
    }
  }
  final partial = File('$output.part');
  final encoder = ZipFileEncoder();
  bool opened = false;
  final metadata = <Map<String, dynamic>>[];
  final csv = StringBuffer('\uFEFF');
  csv.writeln(['파일 경로','원래 파일명','촬영일','날짜 출처','장소','구성원','메모','즐겨찾기','스토리'].map(csvCell).join(','));
  final includedStories = stories.where((s) => s.photoIds.any(map.containsKey)).toList();
  final previewPaths = <String, String>{};
  try {
    encoder.create(partial.path);
    opened = true;
    for (final e in entries) {
      final photo = e.photo;
      final f = File(p.join(base, p.basename(photo.fileName)));
      await encoder.addFile(f, e.path, 0);
      if (photo.previewName != null) {
        final preview = File(p.join(base, p.basename(photo.previewName!)));
        if (await preview.exists() && await preview.length() > 0) {
          final previewPath = 'previews/${photo.id}.jpg';
          await encoder.addFile(preview, previewPath, 0);
          previewPaths[photo.id] = previewPath;
        }
      }
      final titles = includedStories.where((s) => s.photoIds.contains(photo.id)).map((s) => s.title).toList();
      csv.writeln([e.path, photo.sourceName, photo.date.toIso8601String(), photo.dateSource,
        photo.place, photo.people.join(' / '), photo.note, photo.favorite ? 'Y' : 'N', titles.join(' / ')].map(csvCell).join(','));
      metadata.add({
        'id': photo.id, 'path': e.path, 'sourceName': photo.sourceName,
        'captureDate': photo.date.toIso8601String(), 'dateSource': photo.dateSource,
        'place': photo.place, 'people': photo.people, 'note': photo.note,
        'favorite': photo.favorite, 'previewPath': previewPaths[photo.id],
      });
    }
    void addText(String name, String content) {
      final bytes = utf8.encode(content);
      encoder.addArchiveFile(ArchiveFile(name, bytes.length, bytes));
    }
    final exportedStories = includedStories.map((s) => {
      'id': s.id, 'title': s.title, 'description': s.description, 'created': s.created.toIso8601String(),
      'photoIds': s.photoIds.where(map.containsKey).toList(),
    }).toList();
    addText('photo_index.csv', csv.toString());
    addText('albumy_metadata.json', const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': 1, 'generatedAt': DateTime.now().toIso8601String(),
      'photoCount': photos.length, 'photos': metadata, 'stories': exportedStories,
    }));
    final out = StringBuffer('<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>albumy</title><style>body{font:16px system-ui,sans-serif;background:#fff9ef;color:#373226;max-width:1100px;margin:auto;padding:24px}h1{font-size:36px}h2{margin-top:36px}.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));gap:16px}figure{background:white;margin:0;padding:12px;border-radius:14px;overflow-wrap:anywhere}img{width:100%;aspect-ratio:4/3;object-fit:contain;border-radius:9px;background:#f4ead6}figcaption{margin-top:8px}small{color:#635e54}a{color:#715413}p{white-space:pre-wrap}</style></head><body><h1>albumy</h1><p>사진 ${entries.length}장 · 원본 파일은 날짜별 폴더에 있습니다.</p>');
    void figure(ExportEntry e) {
      final photo = e.photo;
      final src = previewPaths[photo.id] ?? e.path;
      out.write('<figure><a href="${html(e.path)}"><img loading="lazy" src="${html(src)}" alt="${html(photo.sourceName)}"></a><figcaption><a href="${html(e.path)}">${html(photo.sourceName)}</a><br><small>${html(dateLabel(photo.date))} · ${html(photo.place)} · ${html(photo.people.join(', '))}</small><p>${html(photo.note)}</p></figcaption></figure>');
    }
    for (final story in includedStories) {
      out.write('<h2>${html(story.title)}</h2><p>${html(story.description)}</p><div class="grid">');
      for (final id in story.photoIds) {
        final entry = map[id];
        if (entry != null) figure(entry);
      }
      out.write('</div>');
    }
    out.write('<h2>전체 사진</h2><div class="grid">');
    for (final entry in entries) { figure(entry); }
    out.write('</div><p>HEIC 등 브라우저가 지원하지 못하는 포맷은 사진 링크로 원본 파일을 여세요.</p></body></html>');
    addText('album_story.html', out.toString());
    addText('README.txt', 'albumy 사진 보관 파일\r\n압축을 먼저 풀고 연도/월/날짜 폴더에서 사진을 확인하세요.\r\nphoto_index.csv: 사진 분류 목록 (UTF-8 BOM)\r\nalbumy_metadata.json: 날짜·장소·구성원·스토리 데이터\r\nalbum_story.html: 인터넷 없이 열람하는 앨범\r\npreviews: HTML 표시용 작은 이미지 (있는 경우에만 생성)\r\n원본 파일에는 위치 등의 개인정보가 포함될 수 있습니다.\r\n');
    await encoder.close();
    opened = false;
    await partial.rename(output);
    return output;
  } catch (_) {
    if (opened) {
      try { await encoder.close(); } catch (_) {}
    }
    if (await partial.exists()) await partial.delete();
    rethrow;
  }
}
