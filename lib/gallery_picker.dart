import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';

class GalleryPicker extends StatefulWidget {
  const GalleryPicker({super.key, required this.imported});
  final Set<String> imported;
  @override
  State<GalleryPicker> createState() => _GalleryPickerState();
}

class _GalleryPickerState extends State<GalleryPicker> {
  final selected = <String, AssetEntity>{};
  final items = <AssetEntity>[];
  final scroll = ScrollController();
  AssetPathEntity? album;
  PermissionState? permission;
  String? error;
  bool loading = true;
  bool paging = false;
  bool more = true;
  int page = 0;
  static const pageSize = 80;
  @override
  void initState() {
    super.initState();
    scroll.addListener(_onScroll);
    _load();
  }
  void _onScroll() {
    if (scroll.hasClients && scroll.position.extentAfter < 700) _next();
  }
  Future<void> _load() async {
    setState(() { loading = true; error = null; items.clear(); selected.clear(); album = null; page = 0; more = true; });
    try {
      final state = await PhotoManager.requestPermissionExtend(requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(type: RequestType.image, mediaLocation: false),
      ));
      if (!mounted) return;
      setState(() => permission = state);
      if (state.hasAccess) {
        final paths = await PhotoManager.getAssetPathList(type: RequestType.image, onlyAll: true);
        if (!mounted) return;
        album = paths.isEmpty ? null : paths.first;
        await _next();
      }
    } catch (e) {
      if (mounted) setState(() => error = '사진을 불러오지 못했어요.\n$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  Future<void> _next() async {
    if (paging || !more || album == null) return;
    setState(() => paging = true);
    try {
      final result = await album!.getAssetListPaged(page: page, size: pageSize);
      if (!mounted) return;
      setState(() {
        items.addAll(result);
        page++;
        more = result.length == pageSize;
      });
    } catch (e) {
      if (mounted) setState(() => error = '추가 사진을 불러오지 못했어요.\n$e');
    } finally {
      if (mounted) setState(() => paging = false);
    }
  }
  @override
  void dispose() { scroll.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final granted = permission?.hasAccess ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('사진 가져오기'), actions: [
        TextButton(onPressed: selected.isEmpty ? null : () => Navigator.pop(context, selected.values.toList()),
          child: Text('가져오기 (${selected.length})')),
      ]),
      body: loading ? const Center(child: CircularProgressIndicator()) : !granted
        ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.photo_library_outlined, size: 56),
          const SizedBox(height: 16),
          Text(error ?? '사진을 가져오려면 사진 접근 권한이 필요해요.', textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(onPressed: () async { await PhotoManager.openSetting(); }, child: const Text('설정 열기')),
          TextButton(onPressed: _load, child: const Text('권한 다시 확인')),
        ])))
        : Column(children: [
          if (permission == PermissionState.limited) Material(
            color: const Color(0xfff8edd7), child: ListTile(
              dense: true, title: const Text('선택한 사진만 접근할 수 있어요.'),
              trailing: TextButton(onPressed: () async { await PhotoManager.openSetting(); }, child: const Text('권한 변경')),
            ),
          ),
          if (error != null) ListTile(title: Text(error!), trailing: TextButton(onPressed: _load, child: const Text('다시 시도'))),
          Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 8), child: Row(children: [
            Expanded(child: Text('가져올 사진을 선택해 주세요. 기존 사진은 건너뜁니다.', style: Theme.of(context).textTheme.bodySmall)),
            TextButton(onPressed: () {
              setState(() {
                for (final a in items) { if (!widget.imported.contains(a.id)) selected[a.id] = a; }
              });
            }, child: const Text('표시된 사진 선택')),
          ])),
          Expanded(child: items.isEmpty
            ? const Center(child: Text('가져올 사진이 없어요.'))
            : GridView.builder(controller: scroll, padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 150, mainAxisSpacing: 5, crossAxisSpacing: 5),
              itemCount: items.length, itemBuilder: (context, index) {
                final asset = items[index];
                final imported = widget.imported.contains(asset.id);
                final checked = selected.containsKey(asset.id);
                return GestureDetector(
                  onTap: imported ? null : () => setState(() {
                    if (checked) { selected.remove(asset.id); } else { selected[asset.id] = asset; }
                  }),
                  child: Stack(fit: StackFit.expand, children: [
                    ClipRRect(borderRadius: BorderRadius.circular(8), child: _AssetThumb(key: ValueKey(asset.id), asset: asset)),
                    if (imported || checked) Container(decoration: BoxDecoration(
                      color: Colors.black26, border: checked ? Border.all(color: const Color(0xfff8c75b), width: 3) : null, borderRadius: BorderRadius.circular(8))),
                    Positioned(top: 7, right: 7, child: CircleAvatar(radius: 13,
                      backgroundColor: checked ? const Color(0xfff8c75b) : Colors.white70,
                      child: Icon(imported ? Icons.check_circle : checked ? Icons.check : Icons.circle_outlined,
                        color: Colors.black87, size: 18))),
                    if (imported) const Positioned(bottom: 6, left: 6, child: Text('저장됨', style: TextStyle(color: Colors.white, shadows: [Shadow(blurRadius: 4)]))),
                  ]),
                );
              })),
          if (paging) const LinearProgressIndicator(),
          if (!paging && more && items.isNotEmpty) TextButton(onPressed: _next, child: const Text('더 보기')),
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(12),
            child: SizedBox(width: double.infinity, child: FilledButton.icon(icon: const Icon(Icons.add_photo_alternate_outlined),
              onPressed: selected.isEmpty ? null : () => Navigator.pop(context, selected.values.toList()),
              label: Text('${selected.length}장 가져오기'))))),
        ]),
    );
  }
}
class _AssetThumb extends StatefulWidget {
  const _AssetThumb({super.key, required this.asset});
  final AssetEntity asset;
  @override State<_AssetThumb> createState() => _AssetThumbState();
}
class _AssetThumbState extends State<_AssetThumb> {
  late final Future<Uint8List?> image = widget.asset.thumbnailDataWithSize(const ThumbnailSize(360, 360));
  @override Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: image, builder: (context, snap) => snap.data == null
      ? const ColoredBox(color: Color(0xffeee5d4), child: Icon(Icons.image_outlined))
      : Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true),
  );
}
