import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import 'models.dart';
import 'store.dart';
import 'exporter.dart';
import 'main.dart' show message, confirm;

class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key, required this.selectedIds, this.storyId});
  final Set<String> selectedIds;
  final String? storyId;
  @override State<ExportScreen> createState() => _ExportScreenState();
}
class _ExportScreenState extends State<ExportScreen> {
  late String scope = widget.storyId != null ? 'story' : widget.selectedIds.isNotEmpty ? 'selected' : 'all';
  late String? storyId = widget.storyId;
  DateTimeRange? period;
  String? lastExport;
  static const channel = MethodChannel('albumy/file_export');
  List<AlbumPhoto> _photos(AlbumStore store) {
    return store.photos.where((photo) {
      if (scope == 'selected') return widget.selectedIds.contains(photo.id);
      if (scope == 'period') return period != null && inDayRange(photo.date, period!.start, period!.end);
      if (scope == 'story') return store.stories.any((s) => s.id == storyId && s.photoIds.contains(photo.id));
      return true;
    }).toList();
  }
  Future<void> _choosePeriod(AlbumStore store) async {
    final now = DateTime.now();
    final earliest = store.photos.isEmpty ? now : (store.photos.toList()..sort((a,b) => a.date.compareTo(b.date))).first.date;
    final range = await showDateRangePicker(context: context,
      firstDate: DateTime(1900), lastDate: DateTime(now.year + 2),
      initialDateRange: period ?? DateTimeRange(start: localDay(earliest.isAfter(now) ? now : earliest), end: localDay(now)));
    if (range != null && mounted) setState(() => period = range);
  }
  Future<void> _generate(AlbumStore store) async {
    final photos = _photos(store);
    if (photos.isEmpty) return;
    try {
      final now = DateTime.now();
      final suffix = const Uuid().v4().substring(0, 8);
      final name = 'albumy_${dayKey(now)}_${timeKey(now)}_$suffix.zip';
      final output = p.join(store.exportDir.path, name);
      final path = await store.task('날짜별 사진 ZIP 만드는 중', () => compute(createExport, <String,dynamic>{
        'mediaDir': store.mediaDir.path, 'output': output,
        'photos': photos.map((x) => x.toJson()).toList(),
        'stories': store.stories.map((x) => x.toJson()).toList(),
      }));
      if (!mounted) return;
      setState(() => lastExport = path);
      message(context, 'ZIP 파일을 만들었어요. 파일 저장 또는 공유를 선택하세요.');
    } catch (e) {
      if (mounted) message(context, '내보내기 실패: $e');
    }
  }
  Future<void> _share(String path, BuildContext anchor) async {
    try {
      final box = anchor.findRenderObject();
      final origin = box is RenderBox ? box.localToGlobal(Offset.zero) & box.size : null;
      if (!await File(path).exists()) throw const FileSystemException('내보내기 파일 없음');
      await SharePlus.instance.share(ShareParams(
        files: [XFile(path, mimeType: 'application/zip')],
        sharePositionOrigin: origin, title: 'albumy 사진 보관 파일',
      ));
    } catch (e) { if (mounted) message(context, '공유에 실패했어요: $e'); }
  }
  Future<void> _saveAndroid(String path, AlbumStore store) async {
    try {
      final saved = await store.task('파일 저장 중', () => channel.invokeMethod<bool>('saveZip', {'path': path, 'name': p.basename(path)}));
      if (saved == true && mounted) message(context, '선택한 위치에 ZIP을 저장했어요.');
    } catch (e) { if (mounted) message(context, '파일 저장 실패: $e'); }
  }
  String _size(File f) {
    try {
      final bytes = f.lengthSync();
      return bytes >= 1024 * 1024 * 1024 ? '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB'
        : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } catch (_) { return ''; }
  }
  @override Widget build(BuildContext context) {
    final store = context.watch<AlbumStore>();
    final chosen = _photos(store);
    List<File> exports = [];
    try {
      exports = store.exportDir.listSync().whereType<File>().where((f) => f.path.endsWith('.zip')).toList()
        ..sort((a,b) => b.path.compareTo(a.path));
    } catch (_) {}
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text('컴퓨터로 사진 보관', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 5), const Text('원본 파일과 날짜별 폴더, 사진 분류 목록을 한 번에 내보내요.', style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 18),
      Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(
        color: const Color(0xfff7e9c6), borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.folder_zip_outlined, size: 30, color: Color(0xff8b671e)), SizedBox(width: 10),
            Expanded(child: Text('날짜별 ZIP 보관', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 12),
          const Text('연도 / 월 / 날짜', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('${DateTime.now().year} / ${two(DateTime.now().month)} / ${dayKey(DateTime.now())} / 사진.jpg',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
          const SizedBox(height: 12),
          const Text('파일명은 촬영일과 시각을 기준으로 중복되지 않게 정리됩니다. 사진 자체는 다시 압축하거나 변환하지 않아요.'),
        ])),
      const SizedBox(height: 18),
      Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('내보낼 사진 선택', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          ChoiceChip(label: const Text('전체 사진'), selected: scope == 'all', onSelected: (_) => setState(() => scope = 'all')),
          ChoiceChip(label: const Text('날짜 범위'), selected: scope == 'period', onSelected: (_) {
            setState(() => scope = 'period'); _choosePeriod(store);
          }),
          if (widget.selectedIds.isNotEmpty) ChoiceChip(label: const Text('선택한 사진'), selected: scope == 'selected', onSelected: (_) => setState(() => scope = 'selected')),
          if (store.stories.isNotEmpty) ChoiceChip(label: const Text('스토리'), selected: scope == 'story', onSelected: (_) {
            setState(() { scope = 'story'; if (!store.stories.any((s) => s.id == storyId)) storyId = store.stories.first.id; });
          }),
        ]),
        if (scope == 'period') Padding(padding: const EdgeInsets.only(top: 9), child: OutlinedButton.icon(
          onPressed: () => _choosePeriod(store), icon: const Icon(Icons.date_range),
          label: Text(period == null ? '기간 선택' : '${dayKey(period!.start)} ~ ${dayKey(period!.end)}'))),
        if (scope == 'story') Padding(padding: const EdgeInsets.only(top: 9), child: Wrap(spacing: 8, runSpacing: 6, children: [
          for (final story in store.stories)
            ChoiceChip(label: Text(story.title), selected: story.id == storyId, onSelected: (_) => setState(() => storyId = story.id)),
        ])),
        const Divider(height: 26),
        Row(children: [
          const Icon(Icons.photo_outlined, size: 19), const SizedBox(width: 8),
          Expanded(child: Text('${chosen.length}장 내보내기', style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        const Text('포함 파일: 사진 원본 · photo_index.csv · albumy_metadata.json · album_story.html'),
        const SizedBox(height: 8),
        const Text('사진에는 원본 위치 정보가 포함될 수 있어요. 저장 공간이 충분한지 확인하고 신뢰할 수 있는 곳에만 공유하세요.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: chosen.isEmpty || store.working ? null : () => _generate(store),
          icon: const Icon(Icons.folder_zip_outlined), label: const Text('ZIP 파일 만들기'))),
      ]))),
      const SizedBox(height: 22),
      const Text('만든 ZIP 파일', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
      const SizedBox(height: 9),
      if (exports.isEmpty) const Text('ZIP을 만들면 여기에 표시됩니다.', style: TextStyle(color: Colors.black54)),
      for (final file in exports) Padding(padding: const EdgeInsets.only(bottom: 10), child: Card(child: Padding(padding: const EdgeInsets.all(13), child: Column(children: [
        Row(children: [
          const Icon(Icons.folder_zip, color: Color(0xffa17826), size: 27),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.basename(file.path), style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis, maxLines: 2),
            Text('${_size(file)}${lastExport == file.path ? ' · 방금 생성됨' : ''}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ])),
          IconButton(tooltip: 'ZIP 삭제', onPressed: store.working ? null : () async {
            if (!await confirm(context, 'ZIP 삭제', '이 기기에 남은 ZIP만 삭제합니다. 원본 사진과 이미 복사한 ZIP은 남습니다.')) return;
            if (!mounted) return;
            try { await file.delete(); if (mounted) setState(() { if (lastExport == file.path) lastExport = null; }); }
            catch (e) { if (mounted) message(context, '삭제 실패: $e'); }
          }, icon: const Icon(Icons.delete_outline)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          if (Platform.isAndroid) ...[
            Expanded(child: OutlinedButton.icon(onPressed: store.working ? null : () => _saveAndroid(file.path, store),
              icon: const Icon(Icons.save_alt), label: const Text('파일로 저장'))),
            const SizedBox(width: 8),
          ],
          Expanded(child: Builder(builder: (anchor) => FilledButton.icon(onPressed: store.working ? null : () => _share(file.path, anchor),
            icon: const Icon(Icons.share_outlined), label: Text(Platform.isIOS ? '파일 저장·공유' : '공유')))),
        ]),
      ])))),
      const SizedBox(height: 12),
      Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('컴퓨터로 옮기는 방법', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 9),
        Text(Platform.isIOS
          ? '1. 파일 저장·공유를 누르고 파일 앱, iCloud Drive 또는 AirDrop을 선택하세요.\n2. USB 연결 시 Finder 또는 Windows Apple Devices의 파일 공유에서도 albumy_exports 폴더를 복사할 수 있습니다.\n3. 컴퓨터에서 ZIP 압축을 풀고 album_story.html을 엽니다.'
          : '1. 파일로 저장을 눌러 다운로드 폴더 등에 ZIP을 저장하세요.\n2. USB 파일 전송 또는 공유 메뉴를 사용해 컴퓨터로 ZIP을 옮기세요.\n3. 압축을 풀고 album_story.html을 엽니다.'),
        const SizedBox(height: 8), const Text('앱을 삭제하기 전에 ZIP을 반드시 컴퓨터나 외장 저장장치에 따로 복사해 주세요.', style: TextStyle(fontWeight: FontWeight.w700)),
      ]))),
      const SizedBox(height: 18),
    ]);
  }
}
