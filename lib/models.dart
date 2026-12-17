import 'package:path/path.dart' as p;

String two(int n) => n.toString().padLeft(2, '0');
String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${two(date.month)}-${two(date.day)}';
String dateLabel(DateTime date) => '${date.year}년 ${date.month}월 ${date.day}일';
String timeKey(DateTime date) => '${two(date.hour)}${two(date.minute)}${two(date.second)}';
DateTime localDay(DateTime date) => DateTime(date.year, date.month, date.day);
bool inDayRange(DateTime date, DateTime from, DateTime to) =>
    !localDay(date).isBefore(localDay(from)) && !localDay(date).isAfter(localDay(to));
String safeExtension(String fileName) {
  final ext = p.extension(fileName).toLowerCase();
  return RegExp(r'^\.[a-z0-9]{1,10}$').hasMatch(ext) ? ext : '.bin';
}
List<String> parsePeople(String text) =>
    text.split(RegExp(r'[,，\n]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList();

class AlbumPhoto {
  const AlbumPhoto({
    required this.id,
    required this.fileName,
    required this.sourceName,
    required this.date,
    this.previewName,
    this.assetId,
    this.place = '',
    this.people = const [],
    this.note = '',
    this.dateSource = 'library',
    this.favorite = false,
  });
  final String id;
  final String fileName;
  final String sourceName;
  final DateTime date;
  final String? previewName;
  final String? assetId;
  final String place;
  final List<String> people;
  final String note;
  final String dateSource;
  final bool favorite;
  AlbumPhoto copyWith({
    DateTime? date, String? place, List<String>? people, String? note,
    String? dateSource, bool? favorite,
  }) => AlbumPhoto(
    id: id, fileName: fileName, sourceName: sourceName, date: date ?? this.date,
    previewName: previewName, assetId: assetId, place: place ?? this.place,
    people: people ?? this.people, note: note ?? this.note,
    dateSource: dateSource ?? this.dateSource, favorite: favorite ?? this.favorite,
  );
  Map<String, dynamic> toJson() => {
    'id': id, 'fileName': fileName, 'sourceName': sourceName,
    'date': date.toIso8601String(), 'dateSource': dateSource,
    'previewName': previewName, 'assetId': assetId, 'place': place,
    'people': people, 'note': note, 'favorite': favorite,
  };
  factory AlbumPhoto.fromJson(Map<String, dynamic> m) => AlbumPhoto(
    id: m['id'] as String, fileName: m['fileName'] as String,
    sourceName: m['sourceName'] as String, date: DateTime.parse(m['date'] as String),
    dateSource: m['dateSource'] as String? ?? 'library',
    previewName: m['previewName'] as String?, assetId: m['assetId'] as String?,
    place: m['place'] as String? ?? '', people: List<String>.from(m['people'] as List? ?? []),
    note: m['note'] as String? ?? '', favorite: m['favorite'] as bool? ?? false,
  );
}

class AlbumStory {
  const AlbumStory({required this.id, required this.title, required this.description,
    required this.photoIds, required this.created});
  final String id;
  final String title;
  final String description;
  final List<String> photoIds;
  final DateTime created;
  Map<String, dynamic> toJson() => {
    'id': id, 'title': title, 'description': description,
    'photoIds': photoIds, 'created': created.toIso8601String(),
  };
  factory AlbumStory.fromJson(Map<String, dynamic> m) => AlbumStory(
    id: m['id'] as String, title: m['title'] as String,
    description: m['description'] as String? ?? '',
    photoIds: List<String>.from(m['photoIds'] as List),
    created: DateTime.parse(m['created'] as String),
  );
  AlbumStory withPhotos(List<String> ids) => AlbumStory(
    id: id, title: title, description: description, photoIds: ids, created: created,
  );
}

class ExportEntry {
  const ExportEntry(this.photo, this.path);
  final AlbumPhoto photo;
  final String path;
}
List<ExportEntry> dateEntries(Iterable<AlbumPhoto> photos) {
  final sorted = photos.toList()..sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });
  final counters = <String, int>{};
  return sorted.map((photo) {
    final day = dayKey(photo.date);
    final index = counters.update(day, (n) => n + 1, ifAbsent: () => 1);
    final file = '${day.replaceAll('-', '')}_${timeKey(photo.date)}_${index.toString().padLeft(4, '0')}${safeExtension(photo.fileName)}';
    return ExportEntry(photo, '${photo.date.year.toString().padLeft(4, '0')}/${two(photo.date.month)}/$day/$file');
  }).toList();
}
