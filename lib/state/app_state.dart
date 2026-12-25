import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/l10n.dart';
import '../core/player_logic.dart';
import '../models/models.dart';
import '../services/media_service.dart';
import '../services/vault_auth.dart';

enum LibraryStatus { loading, ready, denied, error }

class AppState extends ChangeNotifier {
  final MediaService media = MediaService();
  final AppSettings settings = AppSettings();
  LibraryStatus status = LibraryStatus.loading;
  String? errorMessage;
  List<VideoItem> videos = [];
  Set<String> favorites = {};
  List<Playlist> playlists = [];
  Map<String, HistoryEntry> history = {};
  List<String> searchHistory = [];
  Set<String> hiddenKeys = {};
  Set<String> hiddenFolders = {};
  String? _vaultSalt;
  String? _vaultHash;
  bool loaded = false;

  bool get hasVaultPassword => _vaultHash != null && _vaultSalt != null;

  bool isHidden(VideoItem v) => isHiddenVideo(
      key: v.key, folder: v.folder,
      hiddenKeys: hiddenKeys, hiddenFolders: hiddenFolders);

  bool isHiddenKey(String key) {
    if (hiddenKeys.contains(key)) return true;
    final v = byKey(key);
    return v != null && v.folder.isNotEmpty &&
        hiddenFolders.contains(v.folder);
  }

  List<VideoItem> get hiddenVideos => videos.where(isHidden).toList();

  S get s => S(settings.language == 'ar');
  bool get isAr => settings.language == 'ar';

  List<VideoItem> get visibleVideos => videos
      .where((v) =>
          !settings.excludedFolders.contains(v.folder) && !isHidden(v))
      .toList();

  Map<String, List<VideoItem>> get folders {
    final map = <String, List<VideoItem>>{};
    for (final v in visibleVideos) {
      map.putIfAbsent(v.folder.isEmpty ? '—' : v.folder, () => []).add(v);
    }
    return map;
  }

  VideoItem? byKey(String key) {
    for (final v in videos) { if (v.key == key) return v; }
    final h = history[key];
    if (h != null && h.videoJson.isNotEmpty) {
      try { return VideoItem.fromJson(h.videoJson); } catch (_) {}
    }
    return null;
  }

  List<VideoItem> get favoriteVideos => favorites
      .map(byKey)
      .whereType<VideoItem>()
      .where((v) => !isHidden(v))
      .toList();

  List<HistoryEntry> get historySorted {
    final list = history.values
        .where((h) => !isHiddenKey(h.videoKey))
        .toList()
      ..sort((a, b) => b.lastPlayed.compareTo(a.lastPlayed));
    return list;
  }

  List<HistoryEntry> get continueWatching => historySorted
      .where((h) => h.positionMs > 3000 && !h.finished && h.durationMs > 0)
      .toList();

  List<HistoryEntry> get mostPlayed {
    final list = history.values
        .where((h) => h.playCount > 0 && !isHiddenKey(h.videoKey))
        .toList()
      ..sort((a, b) => b.playCount.compareTo(a.playCount));
    return list;
  }

  List<VideoItem> get recentlyAdded {
    final list = List<VideoItem>.from(visibleVideos)
      ..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    return list;
  }

  int get totalSize => visibleVideos.fold(0, (a, v) => a + v.size);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final settingsJson = prefs.getString('settings');
    if (settingsJson != null) {
      try { settings.loadJson(jsonDecode(settingsJson)); } catch (_) {}
    }
    favorites = (prefs.getStringList('favorites') ?? []).toSet();
    searchHistory = prefs.getStringList('searchHistory') ?? [];
    hiddenKeys = (prefs.getStringList('hiddenKeys') ?? []).toSet();
    hiddenFolders = (prefs.getStringList('hiddenFolders') ?? []).toSet();
    _vaultSalt = prefs.getString('vaultSalt');
    _vaultHash = prefs.getString('vaultHash');
    try {
      final pl = prefs.getString('playlists');
      if (pl != null) {
        playlists = (jsonDecode(pl) as List)
            .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e))).toList();
      }
      final hi = prefs.getString('history');
      if (hi != null) {
        for (final e in jsonDecode(hi) as List) {
          final entry = HistoryEntry.fromJson(Map<String, dynamic>.from(e));
          history[entry.videoKey] = entry;
        }
      }
    } catch (_) {}
    loaded = true;
    notifyListeners();
    syncNotifications();
    await refreshLibrary(requestIfNeeded: false);
  }

  Future<void> _save(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is String) { await prefs.setString(key, value); }
    else if (value is List<String>) { await prefs.setStringList(key, value); }
  }

  Future<void> saveSettings() async {
    await _save('settings', jsonEncode(settings.toJson()));
    notifyListeners();
    syncNotifications();
  }

  /// Mirrors notification settings and privacy lists to native storage so
  /// the background worker / ContentObserver respect them (hidden and
  /// excluded items must never trigger a notification).
  void syncNotifications() {
    final st = settings;
    media.syncNotifSettings({
      'enabled': st.notifEnabled,
      'newVideos': st.notifNewVideos,
      'frequencyMinutes': st.notifFrequencyMinutes,
      'onlyWhenClosed': st.notifOnlyWhenClosed,
      'quietEnabled': st.quietHoursEnabled,
      'quietStartMinutes': st.quietStartMinutes,
      'quietEndMinutes': st.quietEndMinutes,
      'language': st.language,
      'hiddenKeys': hiddenKeys.toList(),
      'hiddenFolders': hiddenFolders.toList(),
      'excludedFolders': st.excludedFolders,
    }).catchError((_) {});
  }

  Future<void> refreshLibrary({bool requestIfNeeded = true}) async {
    status = LibraryStatus.loading;
    notifyListeners();
    try {
      var granted = await media.hasPermission();
      if (!granted && requestIfNeeded) granted = await media.requestPermission();
      if (!granted) {
        status = LibraryStatus.denied;
        notifyListeners();
        return;
      }
      videos = await media.queryVideos();
      status = LibraryStatus.ready;
    } catch (e) {
      status = LibraryStatus.error;
      errorMessage = e.toString();
    }
    notifyListeners();
  }

  bool isFavorite(VideoItem v) => favorites.contains(v.key);
  Future<void> toggleFavorite(VideoItem v) async {
    if (!favorites.remove(v.key)) favorites.add(v.key);
    await _save('favorites', favorites.toList());
    notifyListeners();
  }

  Future<Playlist> createPlaylist(String name) async {
    final p = Playlist(
        id: DateTime.now().millisecondsSinceEpoch.toString(), name: name);
    playlists.add(p);
    await _savePlaylists();
    return p;
  }

  Future<void> renamePlaylist(Playlist p, String name) async {
    p.name = name;
    await _savePlaylists();
  }

  Future<void> deletePlaylist(Playlist p) async {
    playlists.remove(p);
    await _savePlaylists();
  }

  Future<void> addToPlaylist(Playlist p, Iterable<VideoItem> items) async {
    for (final v in items) {
      if (!p.videoKeys.contains(v.key)) p.videoKeys.add(v.key);
    }
    await _savePlaylists();
  }

  Future<void> removeFromPlaylist(Playlist p, VideoItem v) async {
    p.videoKeys.remove(v.key);
    await _savePlaylists();
  }

  Future<void> _savePlaylists() async {
    await _save('playlists', jsonEncode(playlists.map((p) => p.toJson()).toList()));
    notifyListeners();
  }

  List<VideoItem> playlistVideos(Playlist p) => p.videoKeys
      .map(byKey)
      .whereType<VideoItem>()
      .where((v) => !isHidden(v))
      .toList();

  // ---- Hidden / vault ----
  Future<void> hideVideo(VideoItem v) async {
    hiddenKeys.add(v.key);
    await _save('hiddenKeys', hiddenKeys.toList());
    notifyListeners();
    syncNotifications();
  }

  Future<void> unhideVideo(VideoItem v) async {
    hiddenKeys.remove(v.key);
    await _save('hiddenKeys', hiddenKeys.toList());
    notifyListeners();
    syncNotifications();
  }

  Future<void> hideFolder(String folder) async {
    hiddenFolders.add(folder);
    await _save('hiddenFolders', hiddenFolders.toList());
    notifyListeners();
    syncNotifications();
  }

  Future<void> unhideFolder(String folder) async {
    hiddenFolders.remove(folder);
    await _save('hiddenFolders', hiddenFolders.toList());
    notifyListeners();
    syncNotifications();
  }

  Future<void> setVaultPassword(String password) async {
    _vaultSalt = VaultAuth.newSalt();
    _vaultHash = VaultAuth.hashPassword(password, _vaultSalt!);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vaultSalt', _vaultSalt!);
    await prefs.setString('vaultHash', _vaultHash!);
    notifyListeners();
  }

  bool verifyVaultPassword(String password) =>
      hasVaultPassword &&
      VaultAuth.verify(password, _vaultSalt!, _vaultHash!);

  /// Remove all local traces of deleted videos.
  Future<void> forgetVideos(List<VideoItem> items) async {
    var changed = false;
    for (final v in items) {
      changed = favorites.remove(v.key) || changed;
      changed = hiddenKeys.remove(v.key) || changed;
      changed = history.remove(v.key) != null || changed;
      for (final p in playlists) {
        changed = p.videoKeys.remove(v.key) || changed;
      }
    }
    if (!changed) return;
    await _save('favorites', favorites.toList());
    await _save('hiddenKeys', hiddenKeys.toList());
    await _saveHistory();
    await _savePlaylists();
  }

  HistoryEntry _entryFor(VideoItem v) => history.putIfAbsent(
      v.key, () => HistoryEntry(videoKey: v.key, videoJson: v.toJson()));

  Future<void> recordPlay(VideoItem v) async {
    final e = _entryFor(v);
    e.playCount++;
    e.lastPlayed = DateTime.now().millisecondsSinceEpoch;
    if (v.durationMs > 0) e.durationMs = v.durationMs;
    await _saveHistory();
  }

  Future<void> recordProgress(VideoItem v, int positionMs, int durationMs) async {
    final e = _entryFor(v);
    e.positionMs = positionMs;
    if (durationMs > 0) e.durationMs = durationMs;
    e.lastPlayed = DateTime.now().millisecondsSinceEpoch;
    if (e.finished) e.positionMs = 0;
    await _saveHistory();
  }

  int resumePosition(VideoItem v) {
    if (!settings.autoResume) return 0;
    final e = history[v.key];
    if (e == null || e.finished) return 0;
    return e.positionMs;
  }

  Future<void> clearHistory() async {
    history.clear();
    await _saveHistory();
  }

  Future<void> _saveHistory() async {
    await _save('history',
        jsonEncode(history.values.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  Future<void> addSearchHistory(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    searchHistory.remove(q);
    searchHistory.insert(0, q);
    if (searchHistory.length > 12) searchHistory = searchHistory.sublist(0, 12);
    await _save('searchHistory', searchHistory);
    notifyListeners();
  }

  Future<void> clearSearchHistory() async {
    searchHistory = [];
    await _save('searchHistory', searchHistory);
    notifyListeners();
  }

  List<VideoItem> sorted(List<VideoItem> items, SortField field, bool asc) {
    final list = List<VideoItem>.from(items);
    int cmp(VideoItem a, VideoItem b) => switch (field) {
          SortField.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          SortField.date => a.dateAdded.compareTo(b.dateAdded),
          SortField.duration => a.durationMs.compareTo(b.durationMs),
          SortField.size => a.size.compareTo(b.size),
        };
    list.sort((a, b) => asc ? cmp(a, b) : cmp(b, a));
    return list;
  }

  SortField get defaultSortField => SortField.values.firstWhere(
      (f) => f.name == settings.sortField, orElse: () => SortField.date);
}
