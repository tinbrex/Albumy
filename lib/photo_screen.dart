import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'models.dart';
import 'store.dart';
import 'main.dart' show message, confirm;
import 'story_screen.dart' show StoryEditor;

class PhotoTile extends StatelessWidget {
  const PhotoTile({super.key, required this.photo, this.fit = BoxFit.cover, this.width = 450});
  final AlbumPhoto photo;
  final BoxFit fit;
  final int width;
  @override Widget build(BuildContext context) {
    final store = context.read<AlbumStore>();
    final path = photo.previewName ?? photo.fileName;
    return Image.file(store.mediaFile(path), fit: fit, cacheWidth: width,
      errorBuilder: (context, e, st) => photo.previewName != null
        ? Image.file(store.mediaFile(photo.fileName), fit: fit, cacheWidth: width, errorBuilder: (_, _, _) => const MissingPhoto())
        : const MissingPhoto());
  }
}
class MissingPhoto extends StatelessWidget {
  const MissingPhoto({super.key});
  @override Widget build(BuildContext context) => const ColoredBox(color: Color(0xfff0e8db),
    child: Center(child: Icon(Icons.image_not_supported_outlined, color: Colors.black45, size: 30)));
}

class PhotoScreen extends StatefulWidget {
  const PhotoScreen({super.key, required this.onImport, required this.onCamera, required this.onExport});
  final VoidCallback onImport, onCamera;
  final void Function(Set<String>) onExport;
  @override State<PhotoScreen> createState() => _PhotoScreenState();
}
class _PhotoScreenState extends State<PhotoScreen> {
  final search = TextEditingController();
  final selected = <String>{};
  String group = '날짜별';
  bool selecting = false;
  String query = '';
  bool favorites = false;
  @override void dispose() { search.dispose(); super.dispose(); }
  Future<void> _delete(AlbumStore store, Set<String> ids) async {
    if (!await confirm(context, '사진 삭제', 'albumy에서 ${ids.length}장을 삭제합니다. 기본 사진 앱의 원본은 삭제하지 않습니다.')) return;
    if (!mounted) return;
    try {
      await store.task('사진 삭제 중', () => store.deletePhotos(ids));
      if (mounted) setState(() { selected.clear(); selecting = false; });
    } catch (e) { if (mounted) message(context, '삭제 실패: $e'); }
  }
  Future<void> _tag(AlbumStore store, Set<String> ids) async {
    final location = TextEditingController();
    final people = TextEditingController();
    bool applyPlace = false, applyPeople = false;
    final values = await showDialog<(String?, List<String>?)>(context: context, builder: (context) => StatefulBuilder(
      builder: (context, setDialog) => AlertDialog(
        title: Text('${ids.length}장 분류 수정'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          CheckboxListTile(value: applyPlace, onChanged: (v) => setDialog(() => applyPlace = v ?? false), title: const Text('장소 일괄 변경'), contentPadding: EdgeInsets.zero),
          TextField(controller: location, enabled: applyPlace, decoration: const InputDecoration(hintText: '예: 제주도')),
          CheckboxListTile(value: applyPeople, onChanged: (v) => setDialog(() => applyPeople = v ?? false), title: const Text('구성원 일괄 변경'), contentPadding: EdgeInsets.zero),
          TextField(controller: people, enabled: applyPeople, decoration: const InputDecoration(hintText: '예: 아빠, 엄마, 아이')),
          const SizedBox(height: 10), const Text('선택한 항목의 기존 값은 새 값으로 바뀝니다. 빈칸으로 저장하면 지워집니다.', style: TextStyle(fontSize: 12)),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          FilledButton(onPressed: !applyPlace && !applyPeople ? null : () => Navigator.pop(context,
            (applyPlace ? location.text.trim() : null, applyPeople ? parsePeople(people.text) : null)), child: const Text('저장'))],
      ),
    ));
    location.dispose(); people.dispose();
    if (!mounted || values == null) return;
    try {
      await store.task('분류 저장 중', () => store.bulkEdit(ids, place: values.$1, people: values.$2));
      if (mounted) setState(() { selected.clear(); selecting = false; });
    } catch (e) { if (mounted) message(context, '저장 실패: $e'); }
  }
  void _story(Set<String> ids) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StoryEditor(initialIds: ids.toList())));
    if (mounted) setState(() { selected.clear(); selecting = false; });
  }
  @override Widget build(BuildContext context) {
    final store = context.watch<AlbumStore>();
    final sorted = store.photos.toList()..sort((a,b) => b.date.compareTo(a.date));
    final filtered = sorted.where((x) {
      final text = [dayKey(x.date), dateLabel(x.date), x.place, x.people.join(' '), x.note, x.sourceName].join(' ').toLowerCase();
      return (!favorites || x.favorite) && (query.isEmpty || text.contains(query.toLowerCase()));
    }).toList();
    final groups = <String, List<AlbumPhoto>>{};
    for (final photo in filtered) {
      final keys = group == '날짜별' ? [dateLabel(photo.date)] : group == '장소별'
        ? [photo.place.isEmpty ? '장소 미지정' : photo.place]
        : photo.people.isEmpty ? ['구성원 미지정'] : photo.people;
      for (final key in keys) { groups.putIfAbsent(key, () => []).add(photo); }
    }
    final validIds = store.photos.map((p) => p.id).toSet();
    final active = selected.intersection(validIds);
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('우리 가족의 순간들', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4), Text('사진 ${store.photos.length}장 · 스토리 ${store.stories.length}개', style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 17),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: widget.onImport, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('사진 가져오기'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: widget.onCamera, icon: const Icon(Icons.camera_alt_outlined), label: const Text('촬영'))),
        ]),
        const SizedBox(height: 14),
        TextField(controller: search, onChanged: (v) => setState(() => query = v.trim()),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: '날짜, 장소, 구성원 검색',
            suffixIcon: query.isEmpty ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () { search.clear(); setState(() => query = ''); }))),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final label in ['날짜별','장소별','구성원별'])
            ChoiceChip(label: Text(label), selected: group == label, onSelected: (_) => setState(() => group = label)),
          FilterChip(label: const Text('즐겨찾기'), avatar: Icon(favorites ? Icons.favorite : Icons.favorite_border, size: 18),
            selected: favorites, onSelected: (v) => setState(() => favorites = v)),
        ]),
      ]))),
      if (filtered.isNotEmpty || selecting) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(selecting ? '${active.length}장 선택' : '${filtered.length}장', style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            if (selecting) TextButton(onPressed: () => setState(() => selected.addAll(filtered.map((x) => x.id))), child: const Text('전체 선택')),
            TextButton(onPressed: () => setState(() { selecting = !selecting; selected.clear(); }), child: Text(selecting ? '취소' : '선택')),
          ]),
          if (selecting) Wrap(spacing: 7, runSpacing: 6, children: [
            ActionChip(avatar: const Icon(Icons.label_outline, size: 18), label: const Text('분류'), onPressed: active.isEmpty ? null : () => _tag(store, active)),
            ActionChip(avatar: const Icon(Icons.auto_stories_outlined, size: 18), label: const Text('스토리'), onPressed: active.isEmpty ? null : () => _story(active)),
            ActionChip(avatar: const Icon(Icons.folder_zip_outlined, size: 18), label: const Text('내보내기'), onPressed: active.isEmpty ? null : () => widget.onExport(active)),
            ActionChip(avatar: const Icon(Icons.delete_outline, size: 18), label: const Text('삭제'), onPressed: active.isEmpty ? null : () => _delete(store, active)),
          ]),
        ]),
      )),
      if (filtered.isEmpty) SliverFillRemaining(hasScrollBody: false, child: Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 82, height: 82, decoration: BoxDecoration(color: const Color(0xfffaedcc), borderRadius: BorderRadius.circular(25)),
          child: const Icon(Icons.photo_album_outlined, size: 42, color: Color(0xff8c6923))),
        const SizedBox(height: 16), Text(store.photos.isEmpty ? '첫 번째 사진을 담아 보세요' : '조건에 맞는 사진이 없어요',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        const SizedBox(height: 8), Text(store.photos.isEmpty ? '사진 앱에서 가족사진을 가져오면 날짜별로 정리돼요.' : '검색어나 즐겨찾기 조건을 바꿔 보세요.', textAlign: TextAlign.center),
      ])))),
      for (final entry in groups.entries) ...[
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 9), child: Row(children: [
          Expanded(child: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
          Text('${entry.value.length}장', style: const TextStyle(color: Colors.black54, fontSize: 12)),
        ]))),
        SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 18), sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 185, crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: 1.04),
          delegate: SliverChildBuilderDelegate((context, i) {
            final photo = entry.value[i], checked = active.contains(photo.id);
            return GestureDetector(
              onLongPress: () => setState(() { selecting = true; selected.add(photo.id); }),
              onTap: () {
                if (selecting) {
                  setState(() { if (checked) { selected.remove(photo.id); } else { selected.add(photo.id); } });
                } else {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoDetail(photoId: photo.id)));
                }
              },
              child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Stack(fit: StackFit.expand, children: [
                PhotoTile(photo: photo),
                if (photo.favorite) const Positioned(bottom: 8, right: 8, child: Icon(Icons.favorite, color: Color(0xffffadba), shadows: [Shadow(blurRadius: 6)])),
                if (selecting) Positioned(top: 7, right: 7, child: CircleAvatar(radius: 13,
                  backgroundColor: checked ? const Color(0xffffd67d) : Colors.white70,
                  child: Icon(checked ? Icons.check : Icons.circle_outlined, color: Colors.black87, size: 18))),
                if (checked) DecoratedBox(decoration: BoxDecoration(border: Border.all(color: const Color(0xffffce62), width: 4), borderRadius: BorderRadius.circular(12))),
              ])),
            );
          }, childCount: entry.value.length),
        )),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 25)),
    ]);
  }
}

class PhotoDetail extends StatefulWidget {
  const PhotoDetail({super.key, required this.photoId});
  final String photoId;
  @override State<PhotoDetail> createState() => _PhotoDetailState();
}
class _PhotoDetailState extends State<PhotoDetail> {
  late final AlbumPhoto original;
  late DateTime date;
  late bool favorite;
  late final TextEditingController place, people, note;
  bool saving = false;
  @override void initState() {
    super.initState();
    original = context.read<AlbumStore>().photos.firstWhere((x) => x.id == widget.photoId);
    date = original.date; favorite = original.favorite;
    place = TextEditingController(text: original.place);
    people = TextEditingController(text: original.people.join(', '));
    note = TextEditingController(text: original.note);
  }
  @override void dispose() { place.dispose(); people.dispose(); note.dispose(); super.dispose(); }
  Future<void> save() async {
    setState(() => saving = true);
    final store = context.read<AlbumStore>();
    try {
      await store.task('사진 정보 저장 중', () => store.updatePhoto(original.copyWith(date: date, place: place.text.trim(),
        note: note.text.trim(), people: parsePeople(people.text), favorite: favorite,
        dateSource: date == original.date ? original.dateSource : 'manual')));
      if (mounted) Navigator.pop(context);
    } catch (e) { if (mounted) { message(context, '저장 실패: $e'); setState(() => saving = false); } }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('사진 정보'), actions: [
      IconButton(tooltip: '즐겨찾기', onPressed: saving ? null : () => setState(() => favorite = !favorite),
        icon: Icon(favorite ? Icons.favorite : Icons.favorite_border, color: favorite ? Colors.redAccent : null)),
      TextButton(onPressed: saving ? null : save, child: const Text('저장')),
    ]),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: ListView(padding: const EdgeInsets.all(18), children: [
      AspectRatio(aspectRatio: 4 / 3, child: ClipRRect(borderRadius: BorderRadius.circular(18),
        child: ColoredBox(color: const Color(0xffefe6d6), child: InteractiveViewer(child: PhotoTile(photo: original, fit: BoxFit.contain, width: 1500))))),
      const SizedBox(height: 10), Text(original.sourceName, style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 16),
      Card(child: ListTile(leading: const Icon(Icons.calendar_today_outlined), title: Text(dateLabel(date)),
        subtitle: Text('날짜 출처: ${date != original.date || original.dateSource == 'manual' ? '직접 지정' : original.dateSource == 'library' ? '사진 보관함' : original.dateSource == 'camera' ? '촬영' : '가져온 시각 (확인 필요)'}'),
        trailing: const Icon(Icons.edit_outlined), onTap: saving ? null : () async {
          final chosen = await showDatePicker(context: context, initialDate: localDay(date), firstDate: DateTime(1900), lastDate: DateTime(DateTime.now().year + 2));
          if (chosen != null && mounted) setState(() => date = DateTime(chosen.year, chosen.month, chosen.day, date.hour, date.minute, date.second));
        })),
      const SizedBox(height: 14),
      TextField(enabled: !saving, controller: place, decoration: const InputDecoration(labelText: '장소', prefixIcon: Icon(Icons.place_outlined), hintText: '예: 제주도')),
      const SizedBox(height: 12),
      TextField(enabled: !saving, controller: people, decoration: const InputDecoration(labelText: '구성원 (쉼표로 구분)', prefixIcon: Icon(Icons.people_outline), hintText: '아빠, 엄마, 아이')),
      const SizedBox(height: 12),
      TextField(enabled: !saving, controller: note, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: '사진 메모', alignLabelWithHint: true)),
      const SizedBox(height: 18), FilledButton(onPressed: saving ? null : save, child: Text(saving ? '저장 중…' : '변경 사항 저장')),
      TextButton.icon(onPressed: saving ? null : () async {
        if (!await confirm(context, '사진 삭제', 'albumy에서만 이 사진을 삭제합니다.')) return;
        if (!mounted) return;
        final store = context.read<AlbumStore>();
        setState(() => saving = true);
        try {
          await store.task('삭제 중', () => store.deletePhotos({original.id}));
          if (mounted) Navigator.pop(context);
        } catch (e) { if (mounted) { setState(() => saving = false); message(context, '삭제 실패: $e'); } }
      }, icon: const Icon(Icons.delete_outline, color: Colors.red), label: const Text('albumy에서 사진 삭제', style: TextStyle(color: Colors.red))),
    ]))),
  );
}
