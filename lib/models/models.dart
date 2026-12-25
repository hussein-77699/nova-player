import '../core/utils.dart';

class VideoItem {
  final int id; // MediaStore id, -1 for external/stream
  final String name;
  final String? path;
  final String uri; // content:// or file path or http url
  final int durationMs;
  final int size;
  final int dateAdded; // epoch seconds
  final int dateModified;
  final String folder;
  final int width, height;
  final String mime;
  final bool isStream;
  final Map<String, String>? headers;

  const VideoItem({
    required this.id, required this.name, this.path, required this.uri,
    this.durationMs = 0, this.size = 0, this.dateAdded = 0, this.dateModified = 0,
    this.folder = '', this.width = 0, this.height = 0, this.mime = '',
    this.isStream = false, this.headers,
  });

  String get key => isStream ? 'stream:$uri' : 'id:$id:$uri';
  Duration get duration => Duration(milliseconds: durationMs);
  String get ext => extOf(name).isNotEmpty ? extOf(name) : extOf(uri);
  String get resolution => (width > 0 && height > 0) ? '${width}×$height' : '—';

  factory VideoItem.fromMap(Map<dynamic, dynamic> m) => VideoItem(
        id: (m['id'] as num?)?.toInt() ?? -1,
        name: m['name'] as String? ?? 'video',
        path: m['path'] as String?,
        uri: m['uri'] as String? ?? '',
        durationMs: (m['duration'] as num?)?.toInt() ?? 0,
        size: (m['size'] as num?)?.toInt() ?? 0,
        dateAdded: (m['dateAdded'] as num?)?.toInt() ?? 0,
        dateModified: (m['dateModified'] as num?)?.toInt() ?? 0,
        folder: m['folder'] as String? ?? '',
        width: (m['width'] as num?)?.toInt() ?? 0,
        height: (m['height'] as num?)?.toInt() ?? 0,
        mime: m['mime'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'path': path, 'uri': uri,
        'durationMs': durationMs, 'size': size, 'dateAdded': dateAdded,
        'dateModified': dateModified, 'folder': folder, 'width': width,
        'height': height, 'mime': mime, 'isStream': isStream,
      };

  factory VideoItem.fromJson(Map<String, dynamic> j) => VideoItem(
        id: (j['id'] as num?)?.toInt() ?? -1,
        name: j['name'] as String? ?? 'video',
        path: j['path'] as String?,
        uri: j['uri'] as String? ?? '',
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        size: (j['size'] as num?)?.toInt() ?? 0,
        dateAdded: (j['dateAdded'] as num?)?.toInt() ?? 0,
        dateModified: (j['dateModified'] as num?)?.toInt() ?? 0,
        folder: j['folder'] as String? ?? '',
        width: (j['width'] as num?)?.toInt() ?? 0,
        height: (j['height'] as num?)?.toInt() ?? 0,
        mime: j['mime'] as String? ?? '',
        isStream: j['isStream'] as bool? ?? false,
      );

  VideoItem copyWith({String? name}) => VideoItem(
        id: id, name: name ?? this.name, path: path, uri: uri,
        durationMs: durationMs, size: size, dateAdded: dateAdded,
        dateModified: dateModified, folder: folder, width: width,
        height: height, mime: mime, isStream: isStream, headers: headers);
}

class Playlist {
  final String id;
  String name;
  final List<String> videoKeys;
  Playlist({required this.id, required this.name, List<String>? videoKeys})
      : videoKeys = videoKeys ?? [];
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'videoKeys': videoKeys};
  factory Playlist.fromJson(Map<String, dynamic> j) => Playlist(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        videoKeys: (j['videoKeys'] as List? ?? []).map((e) => e.toString()).toList(),
      );
}

class HistoryEntry {
  final String videoKey;
  final Map<String, dynamic> videoJson; // snapshot so streams/externals survive
  int positionMs;
  int durationMs;
  int lastPlayed; // epoch ms
  int playCount;
  HistoryEntry({required this.videoKey, required this.videoJson, this.positionMs = 0,
      this.durationMs = 0, this.lastPlayed = 0, this.playCount = 0});
  double get progress =>
      durationMs > 0 ? (positionMs / durationMs).clamp(0.0, 1.0) : 0;
  bool get finished => durationMs > 0 && positionMs >= durationMs - 5000;
  Map<String, dynamic> toJson() => {
        'videoKey': videoKey, 'videoJson': videoJson, 'positionMs': positionMs,
        'durationMs': durationMs, 'lastPlayed': lastPlayed, 'playCount': playCount,
      };
  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        videoKey: j['videoKey'] as String,
        videoJson: Map<String, dynamic>.from(j['videoJson'] as Map? ?? {}),
        positionMs: (j['positionMs'] as num?)?.toInt() ?? 0,
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        lastPlayed: (j['lastPlayed'] as num?)?.toInt() ?? 0,
        playCount: (j['playCount'] as num?)?.toInt() ?? 0,
      );
}

enum SortField { name, date, duration, size }

class AppSettings {
  bool onboarded = false;
  String language = 'ar'; // 'ar' | 'en'
  String themeMode = 'dark'; // dark | light | system
  int accentIndex = 0;
  int startupTab = 0;
  double defaultSpeed = 1.0;
  bool autoResume = true;
  bool autoRotate = true;
  bool gestures = true;
  int doubleTapSeconds = 10;
  double subtitleSize = 18;
  int subtitleColor = 0xFFFFFFFF;
  double subtitleBgOpacity = 0.45;
  double subtitlePosition = 0.08; // fraction from bottom
  int subtitleOffsetMs = 0;
  String sortField = 'date';
  bool sortAsc = false;
  bool gridLayout = true;
  bool thumbnails = true;
  List<String> excludedFolders = [];
  // Notifications (v1.2.0)
  bool notifEnabled = true;
  bool notifNewVideos = true;
  int notifFrequencyMinutes = 60; // 15|60|360|1440|0(manual)
  bool notifOnlyWhenClosed = true;
  bool quietHoursEnabled = false;
  int quietStartMinutes = 23 * 60;
  int quietEndMinutes = 7 * 60;
  bool notifPrompted = false;

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded, 'language': language, 'themeMode': themeMode,
        'accentIndex': accentIndex, 'startupTab': startupTab,
        'defaultSpeed': defaultSpeed, 'autoResume': autoResume,
        'autoRotate': autoRotate, 'gestures': gestures,
        'doubleTapSeconds': doubleTapSeconds, 'subtitleSize': subtitleSize,
        'subtitleColor': subtitleColor, 'subtitleBgOpacity': subtitleBgOpacity,
        'subtitlePosition': subtitlePosition, 'subtitleOffsetMs': subtitleOffsetMs,
        'sortField': sortField, 'sortAsc': sortAsc, 'gridLayout': gridLayout,
        'thumbnails': thumbnails, 'excludedFolders': excludedFolders,
        'notifEnabled': notifEnabled, 'notifNewVideos': notifNewVideos,
        'notifFrequencyMinutes': notifFrequencyMinutes,
        'notifOnlyWhenClosed': notifOnlyWhenClosed,
        'quietHoursEnabled': quietHoursEnabled,
        'quietStartMinutes': quietStartMinutes,
        'quietEndMinutes': quietEndMinutes,
        'notifPrompted': notifPrompted,
      };

  void loadJson(Map<String, dynamic> j) {
    onboarded = j['onboarded'] as bool? ?? false;
    language = j['language'] as String? ?? 'ar';
    themeMode = j['themeMode'] as String? ?? 'dark';
    accentIndex = (j['accentIndex'] as num?)?.toInt() ?? 0;
    startupTab = (j['startupTab'] as num?)?.toInt() ?? 0;
    defaultSpeed = (j['defaultSpeed'] as num?)?.toDouble() ?? 1.0;
    autoResume = j['autoResume'] as bool? ?? true;
    autoRotate = j['autoRotate'] as bool? ?? true;
    gestures = j['gestures'] as bool? ?? true;
    doubleTapSeconds = (j['doubleTapSeconds'] as num?)?.toInt() ?? 10;
    subtitleSize = (j['subtitleSize'] as num?)?.toDouble() ?? 18;
    subtitleColor = (j['subtitleColor'] as num?)?.toInt() ?? 0xFFFFFFFF;
    subtitleBgOpacity = (j['subtitleBgOpacity'] as num?)?.toDouble() ?? 0.45;
    subtitlePosition = (j['subtitlePosition'] as num?)?.toDouble() ?? 0.08;
    subtitleOffsetMs = (j['subtitleOffsetMs'] as num?)?.toInt() ?? 0;
    sortField = j['sortField'] as String? ?? 'date';
    sortAsc = j['sortAsc'] as bool? ?? false;
    gridLayout = j['gridLayout'] as bool? ?? true;
    thumbnails = j['thumbnails'] as bool? ?? true;
    excludedFolders =
        (j['excludedFolders'] as List? ?? []).map((e) => e.toString()).toList();
    notifEnabled = j['notifEnabled'] as bool? ?? true;
    notifNewVideos = j['notifNewVideos'] as bool? ?? true;
    notifFrequencyMinutes =
        (j['notifFrequencyMinutes'] as num?)?.toInt() ?? 60;
    notifOnlyWhenClosed = j['notifOnlyWhenClosed'] as bool? ?? true;
    quietHoursEnabled = j['quietHoursEnabled'] as bool? ?? false;
    quietStartMinutes = (j['quietStartMinutes'] as num?)?.toInt() ?? 23 * 60;
    quietEndMinutes = (j['quietEndMinutes'] as num?)?.toInt() ?? 7 * 60;
    notifPrompted = j['notifPrompted'] as bool? ?? false;
  }
}
