import 'package:flutter/services.dart';
import '../models/models.dart';

class MediaService {
  static const _ch = MethodChannel('nova/media');
  final Map<int, String?> _thumbCache = {};

  Future<bool> hasPermission() async =>
      await _ch.invokeMethod<bool>('hasPermission') ?? false;
  Future<bool> requestPermission() async =>
      await _ch.invokeMethod<bool>('requestPermission') ?? false;
  Future<void> openAppSettings() => _ch.invokeMethod('openAppSettings');
  Future<String?> pendingIntentUri() =>
      _ch.invokeMethod<String>('pendingIntentUri');

  Future<List<VideoItem>> queryVideos() async {
    final raw = await _ch.invokeMethod<List<dynamic>>('queryVideos') ?? [];
    return raw.map((e) => VideoItem.fromMap(e as Map)).toList();
  }

  Future<String?> thumbnail(int id) async {
    if (_thumbCache.containsKey(id)) return _thumbCache[id];
    try {
      final p = await _ch.invokeMethod<String>('thumbnail', {'id': id});
      _thumbCache[id] = p;
      return p;
    } catch (_) { return null; }
  }

  Future<Map<String, String>?> pickFile(List<String> mimes) async {
    final r = await _ch.invokeMethod<Map<dynamic, dynamic>>('pickFile', {'mimes': mimes});
    if (r == null) return null;
    return {'uri': r['uri'].toString(), 'name': r['name'].toString()};
  }

  Future<String?> readText(String uri) =>
      _ch.invokeMethod<String>('readText', {'uri': uri});

  Future<Map<String, String>?> sidecarSubtitle(String path) async {
    final r = await _ch.invokeMethod<Map<dynamic, dynamic>>(
        'sidecarSubtitle', {'path': path});
    if (r == null) return null;
    return {'name': r['name'].toString(), 'content': r['content'].toString()};
  }

  Future<bool> deleteVideo(String uri) async =>
      await _ch.invokeMethod<bool>('deleteVideo', {'uri': uri}) ?? false;

  /// Batch delete. On Android 11+ this shows the system consent dialog for
  /// media the app does not own. Returns how many items were deleted.
  Future<int> deleteVideos(List<String> uris) async =>
      await _ch.invokeMethod<int>('deleteVideos', {'uris': uris}) ?? 0;

  /// FLAG_KEEP_SCREEN_ON while a video is playing.
  Future<void> setKeepScreenOn(bool on) =>
      _ch.invokeMethod('setKeepScreenOn', {'on': on});

  /// 'available' | 'not_enrolled' | 'no_hardware' | 'unavailable'
  Future<String> biometricStatus() async =>
      await _ch.invokeMethod<String>('biometricStatus') ?? 'unavailable';

  /// 'success' | 'cancelled' | 'error'
  Future<String> authenticateBiometric({
    required String title,
    required String subtitle,
    required String cancelLabel,
  }) async =>
      await _ch.invokeMethod<String>('authenticateBiometric', {
        'title': title,
        'subtitle': subtitle,
        'cancel': cancelLabel,
      }) ??
      'error';
  Future<bool> renameVideo(String uri, String name) async =>
      await _ch.invokeMethod<bool>('renameVideo', {'uri': uri, 'name': name}) ?? false;

  Future<void> setBrightness(double v) =>
      _ch.invokeMethod('setBrightness', {'value': v});
  Future<double> getBrightness() async =>
      await _ch.invokeMethod<double>('getBrightness') ?? 0.5;
  Future<double> getVolume() async =>
      await _ch.invokeMethod<double>('getVolume') ?? 0.5;
  Future<void> setVolume(double v) => _ch.invokeMethod('setVolume', {'value': v});

  Future<bool> enterPip(int w, int h) async =>
      await _ch.invokeMethod<bool>('enterPip', {'width': w, 'height': h}) ?? false;
  Future<bool> isInPip() async =>
      await _ch.invokeMethod<bool>('isInPip') ?? false;

  Future<int> cacheSize() async =>
      await _ch.invokeMethod<int>('cacheSize') ?? 0;
  Future<void> clearCache() async {
    _thumbCache.clear();
    await _ch.invokeMethod('clearCache');
  }

  Future<Map<String, int>?> storageInfo() async {
    final r = await _ch.invokeMethod<Map<dynamic, dynamic>>('storageInfo');
    if (r == null) return null;
    return {'total': (r['total'] as num).toInt(),
            'available': (r['available'] as num).toInt()};
  }

  // ---- Notifications (v1.2.0) ----
  /// {permissionGranted, mediaGranted, baselined, knownCount, lastCheckMs,
  ///  pendingCount}
  Future<Map<String, dynamic>> notifStatus() async {
    final r = await _ch.invokeMethod<Map<dynamic, dynamic>>('notifStatus');
    return r?.map((k, v) => MapEntry(k.toString(), v)) ?? {};
  }

  Future<bool> requestNotifPermission() async =>
      await _ch.invokeMethod<bool>('requestNotifPermission') ?? false;

  /// Mirrors notification settings + privacy lists to native storage so the
  /// background worker and ContentObserver can use them, (re)schedules the
  /// periodic check, and establishes the baseline on first enable.
  Future<void> syncNotifSettings(Map<String, dynamic> settings) =>
      _ch.invokeMethod('syncNotifSettings', settings);

  /// Runs a new-video check now. Returns {newCount, baselined}.
  Future<Map<String, dynamic>> checkNewVideos() async {
    final r = await _ch.invokeMethod<Map<dynamic, dynamic>>('checkNewVideos');
    return r?.map((k, v) => MapEntry(k.toString(), v)) ?? {};
  }

  Future<void> resetNotifBaseline() => _ch.invokeMethod('resetNotifBaseline');
  Future<bool> testNotification() async =>
      await _ch.invokeMethod<bool>('testNotification') ?? false;
  Future<void> openNotifSettings() => _ch.invokeMethod('openNotifSettings');
  Future<void> openNotifChannelSettings() =>
      _ch.invokeMethod('openNotifChannelSettings');
  Future<void> openBatterySettings() =>
      _ch.invokeMethod('openBatterySettings');

  /// Consumes a pending notification tap: {action: 'video'|'recent', id}.
  Future<Map<String, dynamic>?> pendingNotificationAction() async {
    final r =
        await _ch.invokeMethod<Map<dynamic, dynamic>>('pendingNotifAction');
    return r?.map((k, v) => MapEntry(k.toString(), v));
  }
}
