import 'dart:convert';
import 'dart:io';
import 'package:albumy/models.dart';
import 'package:albumy/exporter.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

AlbumPhoto photo(String id, DateTime date, {String extension = '.jpg', String note = ''}) =>
    AlbumPhoto(id: id, fileName: '$id$extension', sourceName: 'family$extension',
      date: date, place: '제주', people: const ['아빠', '엄마'], note: note);

void main() {
  test('날짜 폴더와 파일명 충돌 방지, HEIC 확장자 유지', () {
    final date = DateTime(2026, 12, 17, 10, 30, 25);
    final entries = dateEntries([photo('b', date, extension: '.HEIC'), photo('a', date)]);
    expect(entries.first.path, '2026/12/2026-12-17/20261217_103025_0001.jpg');
    expect(entries.last.path, '2026/12/2026-12-17/20261217_103025_0002.heic');
    expect(inDayRange(date, DateTime(2026,12,17), DateTime(2026,12,17)), isTrue);
  });
  test('CSV escape and formula protection', () {
    expect(csvCell('a,"b"'), '"a,""b"""');
    expect(csvCell('=2+2'), '"\'=2+2"');
    expect(html('<script>'), '&lt;script&gt;');
  });
  test('원본 바이트와 분류 정보를 ZIP에 보존', () async {
    final dir = await Directory.systemTemp.createTemp('albumy_test');
    addTearDown(() => dir.delete(recursive: true));
    final a = photo('a', DateTime(2026, 12, 17, 10), note: '<hello>');
    final b = photo('b', DateTime(2025, 2, 3, 1), extension: '.heic');
    final bytesA = [1, 2, 3, 4, 5], bytesB = [8, 6, 7];
    await File(p.join(dir.path, a.fileName)).writeAsBytes(bytesA);
    await File(p.join(dir.path, b.fileName)).writeAsBytes(bytesB);
    final story = AlbumStory(id:'story', title:'가족 여행', description:'기억', photoIds:['a','b'], created:DateTime(2026));
    final target = p.join(dir.path, 'export.zip');
    await createExport({'photos':[a.toJson(), b.toJson()], 'stories':[story.toJson()], 'mediaDir':dir.path, 'output':target});
    final archive = ZipDecoder().decodeBytes(await File(target).readAsBytes());
    expect(archive.findFile('2026/12/2026-12-17/20261217_100000_0001.jpg')?.content, bytesA);
    expect(archive.findFile('2025/02/2025-02-03/20250203_010000_0001.heic')?.content, bytesB);
    final json = jsonDecode(utf8.decode(archive.findFile('albumy_metadata.json')!.content));
    expect(json['photoCount'], 2);
    expect(json['stories'][0]['title'], '가족 여행');
    expect(utf8.decode(archive.findFile('photo_index.csv')!.content), contains('아빠'));
    expect(utf8.decode(archive.findFile('album_story.html')!.content), contains('&lt;hello&gt;'));
  });
  test('누락된 원본이 있으면 ZIP을 만들지 않음', () async {
    final dir = await Directory.systemTemp.createTemp('albumy_missing');
    addTearDown(() => dir.delete(recursive: true));
    final target = p.join(dir.path,'missing.zip');
    await expectLater(createExport({'photos':[photo('missing', DateTime(2026)).toJson()],
      'stories':[], 'mediaDir':dir.path, 'output':target}), throwsA(isA<FileSystemException>()));
    expect(await File(target).exists(), isFalse);
  });
}
