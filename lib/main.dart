import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import 'models.dart';
import 'store.dart';
import 'gallery_picker.dart';
import 'photo_screen.dart';
import 'story_screen.dart';
import 'export_screen.dart';

const ink = Color(0xff38352e);
const cream = Color(0xfffffbf4);
const yellow = Color(0xffffdb82);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ChangeNotifierProvider(create: (_) => AlbumStore()..load(), child: const AlbumyApp()));
}

class AlbumyApp extends StatelessWidget {
  const AlbumyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: 'albumy',
    locale: const Locale('ko'),
    supportedLocales: const [Locale('ko'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true, scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xffe3af40), brightness: Brightness.light,
        primary: const Color(0xff775817), surface: Colors.white, onSurface: ink,
        primaryContainer: yellow, onPrimaryContainer: ink),
      appBarTheme: const AppBarThemeData(backgroundColor: cream, surfaceTintColor: Colors.transparent, foregroundColor: ink),
      navigationBarTheme: const NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: yellow,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow),
      inputDecorationTheme: const InputDecorationThemeData(filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(15)), borderSide: BorderSide.none)),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: yellow, foregroundColor: ink, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        foregroundColor: ink, side: const BorderSide(color: Color(0xffddd3be)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)))),
      cardTheme: CardThemeData(color: Colors.white, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    ),
    home: const AlbumHome(),
  );
}

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}
Future<bool> confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(title), content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('삭제')),
      ],
    )) ?? false;

class AlbumHome extends StatefulWidget {
  const AlbumHome({super.key});
  @override State<AlbumHome> createState() => _AlbumHomeState();
}
class _AlbumHomeState extends State<AlbumHome> {
  int tab = 0;
  Set<String> exportIds = {};
  String? exportStory;
  int exportRevision = 0;
  bool recovered = false;
  final picker = ImagePicker();

  Future<void> _recover(AlbumStore store) async {
    if (!Platform.isAndroid || recovered) return;
    recovered = true;
    try {
      final response = await picker.retrieveLostData();
      final files = response.files ?? [];
      if (files.isEmpty) return;
      await store.task('중단된 촬영 복구 중', () async {
        for (final file in files) { await store.importCamera(file.path); }
      });
      if (mounted) message(context, '복구한 사진의 날짜를 확인해 주세요.');
    } catch (e) {
      if (mounted) message(context, '촬영 복구에 실패했어요: $e');
    }
  }
  Future<void> importGallery() async {
    final store = context.read<AlbumStore>();
    final assets = await Navigator.of(context).push<List<AssetEntity>>(MaterialPageRoute(
      builder: (_) => GalleryPicker(imported: store.assetIds)));
    if (!mounted || assets == null || assets.isEmpty) return;
    try {
      final result = await store.task('가져오는 중', () => store.importAssets(assets));
      if (mounted) message(context, '${result.$1}장 저장 완료${result.$2 > 0 ? ' · ${result.$2}장 실패 (원본 접근 또는 용량 확인)' : ''}');
    } catch (e) {
      if (mounted) message(context, '가져오기 실패: $e');
    }
  }
  Future<void> camera() async {
    final store = context.read<AlbumStore>();
    try {
      await store.task('카메라 열기', () async {
        final image = await picker.pickImage(source: ImageSource.camera);
        if (image != null) {
          store.setProgress('촬영한 사진 저장 중');
          await store.importCamera(image.path, captured: DateTime.now());
        }
      });
    } catch (e) {
      if (mounted) message(context, '촬영할 수 없어요. 카메라 권한이나 저장 용량을 확인해 주세요. ($e)');
    }
  }
  void openExport(Set<String> ids, {String? storyId}) => setState(() {
    exportIds = {...ids};
    exportStory = storyId;
    exportRevision++;
    tab = 2;
  });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AlbumStore>();
    if (!store.ready) {
      return Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24), child: store.loadError == null
        ? const Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 66, height: 66, child: Image(image: AssetImage('assets/icon.png'))),
          SizedBox(height: 18), CircularProgressIndicator(),
        ])
        : Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, size: 44), const SizedBox(height: 16),
          Text(store.loadError!, textAlign: TextAlign.center),
          FilledButton(onPressed: store.load, child: const Text('다시 시도')),
        ]))));
    }
    if (!recovered && Platform.isAndroid) WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recover(store);
    });
    const destinations = [
      NavigationDestination(icon: Icon(Icons.photo_library_outlined), selectedIcon: Icon(Icons.photo_library), label: '사진'),
      NavigationDestination(icon: Icon(Icons.auto_stories_outlined), selectedIcon: Icon(Icons.auto_stories), label: '스토리'),
      NavigationDestination(icon: Icon(Icons.folder_zip_outlined), selectedIcon: Icon(Icons.folder_zip), label: '내보내기'),
    ];
    final pages = IndexedStack(index: tab, children: [
      PhotoScreen(onImport: importGallery, onCamera: camera, onExport: openExport),
      StoryScreen(onExport: (story) => openExport(story.photoIds.toSet(), storyId: story.id)),
      ExportScreen(key: ValueKey(exportRevision), selectedIds: exportIds, storyId: exportStory),
    ]);
    final wide = MediaQuery.sizeOf(context).width >= 790;
    return Scaffold(
      appBar: AppBar(title: Row(mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/icon.png', width: 37, height: 37)),
        const SizedBox(width: 10), const Text('albumy', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -1.2)),
      ]), actions: [
        IconButton(tooltip: '보관 방법', icon: const Icon(Icons.info_outline), onPressed: () => showDialog<void>(
          context: context, builder: (_) => AlertDialog(title: const Text('우리 가족의 사진 보관함'), content: const Text(
            '사진은 이 기기에 복사되어 저장됩니다. 기본 사진 앱의 파일은 변경하지 않습니다.\n\n'
            '내보내기에서 ZIP을 저장하거나 공유하면 컴퓨터에서 날짜별 폴더로 확인할 수 있습니다.\n\n'
            '앱을 삭제하기 전에는 반드시 ZIP을 외부에 보관하세요. ZIP에는 원본의 위치 등 개인정보가 포함될 수 있습니다.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('닫기'))]))),
        const SizedBox(width: 6),
      ]),
      body: Stack(children: [
        if (wide) Row(children: [
          NavigationRail(selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i),
            labelType: NavigationRailLabelType.all, backgroundColor: Colors.white,
            destinations: const [
              NavigationRailDestination(icon: Icon(Icons.photo_library_outlined), selectedIcon: Icon(Icons.photo_library), label: Text('사진')),
              NavigationRailDestination(icon: Icon(Icons.auto_stories_outlined), selectedIcon: Icon(Icons.auto_stories), label: Text('스토리')),
              NavigationRailDestination(icon: Icon(Icons.folder_zip_outlined), selectedIcon: Icon(Icons.folder_zip), label: Text('내보내기')),
            ]),
          const VerticalDivider(width: 1), Expanded(child: pages),
        ]) else pages,
        if (store.working) Positioned.fill(child: AbsorbPointer(child: ColoredBox(color: Colors.black26,
          child: Center(child: Card(child: Padding(padding: const EdgeInsets.all(26), child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(), const SizedBox(height: 16),
            Text(store.progress, textAlign: TextAlign.center), const SizedBox(height: 6),
            const Text('완료할 때까지 잠시 기다려 주세요.', style: TextStyle(fontSize: 12)),
          ]))))))),
      ]),
      bottomNavigationBar: wide ? null : NavigationBar(selectedIndex: tab,
        onDestinationSelected: store.working ? null : (i) => setState(() => tab = i), destinations: destinations),
    );
  }
}
