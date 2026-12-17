import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models.dart';
import 'store.dart';
import 'photo_screen.dart' show PhotoTile;
import 'main.dart' show message, confirm;

class StoryScreen extends StatelessWidget {
  const StoryScreen({super.key, required this.onExport});
  final void Function(AlbumStory) onExport;
  @override Widget build(BuildContext context) {
    final store = context.watch<AlbumStore>();
    final stories = store.stories.toList()..sort((a,b) => b.created.compareTo(a.created));
    final photoById = {for (final photo in store.photos) photo.id: photo};
    return ListView(padding: const EdgeInsets.all(18), children: [
      Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('앨범 스토리', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const Text('사진을 묶어 우리 가족의 이야기를 남겨요.', style: TextStyle(color: Colors.black54)),
        ])),
        const SizedBox(width: 8),
        FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoryEditor())),
          icon: const Icon(Icons.add), label: const Text('새 스토리')),
      ]),
      const SizedBox(height: 22),
      if (stories.isEmpty) Container(padding: const EdgeInsets.all(30), decoration: BoxDecoration(
        color: const Color(0xfff4e8f0), borderRadius: BorderRadius.circular(20)), child: const Column(children: [
          Icon(Icons.auto_stories_outlined, size: 48, color: Color(0xff866486)),
          SizedBox(height: 12), Text('아직 만들어진 이야기가 없어요', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          SizedBox(height: 6), Text('첫 여행이나 특별했던 날을 스토리로 만들어 보세요.', textAlign: TextAlign.center),
      ])),
      LayoutBuilder(builder: (context, constraints) => Wrap(spacing: 14, runSpacing: 14, children: [
        for (final story in stories)
          SizedBox(width: constraints.maxWidth >= 640 ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth,
            child: Card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StoryEditor(existing: story))),
                child: AspectRatio(aspectRatio: 16 / 8, child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                  child: story.photoIds.where(photoById.containsKey).isEmpty
                    ? const ColoredBox(color: Color(0xffe8eee1), child: Center(child: Icon(Icons.auto_stories_outlined, size: 54)))
                    : PhotoTile(photo: photoById[story.photoIds.firstWhere(photoById.containsKey)]!, width: 900)))),
              Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(story.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
                const SizedBox(height: 5),
                Text('${story.photoIds.where(photoById.containsKey).length}장 · ${dateLabel(story.created)}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                if (story.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text(story.description, maxLines: 2, overflow: TextOverflow.ellipsis)),
              ])),
              Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 6), child: Wrap(children: [
                TextButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StoryEditor(existing: story))),
                  icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('편집')),
                TextButton.icon(onPressed: story.photoIds.where(photoById.containsKey).isEmpty ? null : () => onExport(story),
                  icon: const Icon(Icons.folder_zip_outlined, size: 18), label: const Text('내보내기')),
                TextButton.icon(onPressed: () async {
                  if (!await confirm(context, '스토리 삭제', '이 스토리를 삭제합니다. 사진 자체는 남아 있어요.')) return;
                  if (!context.mounted) return;
                  try { await store.task('스토리 삭제 중', () => store.deleteStory(story.id)); }
                  catch (e) { if (context.mounted) message(context, '삭제 실패: $e'); }
                }, icon: const Icon(Icons.delete_outline, size: 18), label: const Text('삭제')),
              ])),
            ])),
          ),
      ])),
    ]);
  }
}

class StoryEditor extends StatefulWidget {
  const StoryEditor({super.key, this.existing, this.initialIds = const []});
  final AlbumStory? existing;
  final List<String> initialIds;
  @override State<StoryEditor> createState() => _StoryEditorState();
}
class _StoryEditorState extends State<StoryEditor> {
  late final TextEditingController title, description;
  late List<String> ids;
  bool saving = false;
  @override void initState() {
    super.initState();
    title = TextEditingController(text: widget.existing?.title ?? '');
    description = TextEditingController(text: widget.existing?.description ?? '');
    ids = [...(widget.existing?.photoIds ?? widget.initialIds)].toSet().toList();
  }
  @override void dispose() { title.dispose(); description.dispose(); super.dispose(); }
  Future<void> addPhotos() async {
    final store = context.read<AlbumStore>();
    final all = store.photos.toList()..sort((a,b) => b.date.compareTo(a.date));
    final choice = await Navigator.push<List<String>>(context, MaterialPageRoute(builder: (_) => _StoryPhotoPicker(photos: all, selected: ids)));
    if (mounted && choice != null) setState(() => ids = choice);
  }
  Future<void> save() async {
    if (title.text.trim().isEmpty) { message(context, '스토리 제목을 입력해 주세요.'); return; }
    if (ids.isEmpty) { message(context, '사진을 한 장 이상 선택해 주세요.'); return; }
    setState(() => saving = true);
    final store = context.read<AlbumStore>();
    try {
      await store.task('스토리 저장 중', () => store.saveStory(existing: widget.existing, title: title.text,
        description: description.text, ids: ids));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) { message(context, '저장 실패: $e'); setState(() => saving = false); }
    }
  }
  @override Widget build(BuildContext context) {
    final store = context.watch<AlbumStore>();
    final map = {for (final x in store.photos) x.id: x};
    final visible = ids.where(map.containsKey).toList();
    return Scaffold(appBar: AppBar(title: Text(widget.existing == null ? '새 스토리' : '스토리 편집'),
      actions: [TextButton(onPressed: saving ? null : save, child: const Text('저장'))]),
      body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(18), child: Column(children: [
            TextField(controller: title, enabled: !saving, textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: '스토리 제목', hintText: '예: 첫 가족 여행')),
            const SizedBox(height: 12),
            TextField(controller: description, enabled: !saving, maxLines: 3,
              decoration: const InputDecoration(labelText: '우리 이야기', hintText: '기억하고 싶은 이야기를 적어 보세요.', alignLabelWithHint: true)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Text('사진 ${visible.length}장 · 드래그해서 순서 변경', style: const TextStyle(fontWeight: FontWeight.w700))),
              TextButton.icon(onPressed: saving ? null : addPhotos, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('사진 선택')),
            ]),
          ])),
          Expanded(child: visible.isEmpty ? const Center(child: Text('스토리에 담을 사진을 선택해 주세요.'))
            : ReorderableListView.builder(padding: const EdgeInsets.symmetric(horizontal: 18),
              buildDefaultDragHandles: false,
              itemCount: visible.length, onReorder: (oldIndex, newIndex) {
                if (saving) return;
                setState(() {
                  final updated = [...visible];
                  if (newIndex > oldIndex) newIndex--;
                  updated.insert(newIndex, updated.removeAt(oldIndex));
                  ids = updated;
                });
              },
              itemBuilder: (context, index) {
                final photo = map[visible[index]]!;
                return Padding(key: ValueKey(photo.id), padding: const EdgeInsets.only(bottom: 8), child: Card(child: ListTile(
                  leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 54, height: 54, child: PhotoTile(photo: photo))),
                  title: Text(dateLabel(photo.date)), subtitle: Text(photo.place.isEmpty ? photo.sourceName : photo.place, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: '스토리에서 제외', onPressed: saving ? null : () => setState(() => ids.remove(photo.id)), icon: const Icon(Icons.close)),
                    ReorderableDragStartListener(index: index, enabled: !saving, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle))),
                  ]),
                )));
              })),
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(18), child: SizedBox(width: double.infinity,
            child: FilledButton(onPressed: saving ? null : save, child: Text(saving ? '저장 중…' : '스토리 저장'))))),
        ]),
      )),
    );
  }
}
class _StoryPhotoPicker extends StatefulWidget {
  const _StoryPhotoPicker({required this.photos, required this.selected});
  final List<AlbumPhoto> photos;
  final List<String> selected;
  @override State<_StoryPhotoPicker> createState() => _StoryPhotoPickerState();
}
class _StoryPhotoPickerState extends State<_StoryPhotoPicker> {
  late final List<String> selected = [...widget.selected];
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('스토리 사진 선택'), actions: [
      TextButton(onPressed: () => Navigator.pop(context, selected), child: Text('완료 (${selected.length})')),
    ]),
    body: widget.photos.isEmpty ? const Center(child: Text('먼저 사진 탭에서 사진을 가져와 주세요.'))
      : GridView.builder(padding: const EdgeInsets.all(10), itemCount: widget.photos.length,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 155, mainAxisSpacing: 6, crossAxisSpacing: 6),
        itemBuilder: (context, index) {
          final photo = widget.photos[index], chosen = selected.contains(photo.id);
          return GestureDetector(onTap: () => setState(() { if (chosen) { selected.remove(photo.id); } else { selected.add(photo.id); } }),
            child: ClipRRect(borderRadius: BorderRadius.circular(9), child: Stack(fit: StackFit.expand, children: [
              PhotoTile(photo: photo),
              if (chosen) Container(decoration: BoxDecoration(border: Border.all(color: const Color(0xffffd57c), width: 4))),
              Positioned(top: 7, right: 7, child: CircleAvatar(radius: 13, backgroundColor: chosen ? const Color(0xffffd57c) : Colors.white70,
                child: chosen ? Text('${selected.indexOf(photo.id) + 1}', style: const TextStyle(color: Colors.black87, fontSize: 11)) : const Icon(Icons.circle_outlined, size: 18, color: Colors.black87))),
            ])));
        }),
  );
}
