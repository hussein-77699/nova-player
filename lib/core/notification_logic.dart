// Pure, unit-testable logic for the new-video notification system.
// The Kotlin side mirrors these rules; keep both in sync.

/// IDs present in [currentIds] but not in [knownIds] — the newly added
/// videos. Order follows [currentIds] (newest first from MediaStore).
List<int> diffNewVideoIds(Set<int> knownIds, List<int> currentIds) =>
    currentIds.where((id) => !knownIds.contains(id)).toList();

/// Whether a video must be excluded from notifications for privacy:
/// hidden individually, in a hidden folder, or in an excluded folder.
bool isNotificationSuppressed({
  required int id,
  required String folder,
  required Set<int> hiddenIds,
  required Set<String> hiddenFolders,
  required List<String> excludedFolders,
}) =>
    hiddenIds.contains(id) ||
    (folder.isNotEmpty && hiddenFolders.contains(folder)) ||
    (folder.isNotEmpty && excludedFolders.contains(folder));

/// Extracts MediaStore ids from vault keys of the form `id:<id>:<uri>`.
Set<int> hiddenIdsFromKeys(Set<String> hiddenKeys) {
  final out = <int>{};
  for (final key in hiddenKeys) {
    final parts = key.split(':');
    if (parts.length >= 2 && parts[0] == 'id') {
      final id = int.tryParse(parts[1]);
      if (id != null) out.add(id);
    }
  }
  return out;
}

/// Whether [nowMinutes] (minutes since midnight) falls inside the quiet
/// window [startMinutes]–[endMinutes], which may wrap past midnight
/// (e.g. 23:00–07:00). Equal start/end means no quiet window.
bool isQuietTime(int nowMinutes, int startMinutes, int endMinutes) {
  if (startMinutes == endMinutes) return false;
  if (startMinutes < endMinutes) {
    return nowMinutes >= startMinutes && nowMinutes < endMinutes;
  }
  return nowMinutes >= startMinutes || nowMinutes < endMinutes;
}

/// Minutes from [nowMinutes] until the quiet window ends (0 if not quiet).
int minutesUntilQuietEnd(int nowMinutes, int startMinutes, int endMinutes) {
  if (!isQuietTime(nowMinutes, startMinutes, endMinutes)) return 0;
  if (nowMinutes < endMinutes) return endMinutes - nowMinutes;
  return (24 * 60 - nowMinutes) + endMinutes;
}

class NotificationMessage {
  final String title;
  final String body;
  final List<String> lines; // inbox-style lines for 3+ videos
  const NotificationMessage(this.title, this.body, this.lines);
}

/// Count-aware notification text, exactly as requested:
/// 1 video → its name; 2 → both names; 3+ → "N new videos" + list.
NotificationMessage buildNewVideosMessage(
  List<String> names, {
  required bool ar,
  String singleSubtitle = '',
}) {
  final count = names.length;
  if (count == 0) return const NotificationMessage('', '', []);
  if (count == 1) {
    return NotificationMessage(
      ar ? 'فيديو جديد' : 'New video',
      singleSubtitle.isEmpty ? names.first : '${names.first}\n$singleSubtitle',
      const [],
    );
  }
  if (count == 2) {
    return NotificationMessage(
      ar ? 'فيديوهان جديدان' : '2 new videos',
      '${names[0]}\n${names[1]}',
      names,
    );
  }
  final shown = names.take(5).toList();
  final extra = count - shown.length;
  final lines = [
    ...shown,
    if (extra > 0) ar ? '+$extra أخرى' : '+$extra more',
  ];
  return NotificationMessage(
    ar ? 'تمت إضافة $count فيديوهات جديدة' : '$count new videos added',
    lines.join('\n'),
    lines,
  );
}

/// Check-frequency options in minutes; 0 = manual / app-open only.
/// 15 is WorkManager's minimum periodic interval.
const notificationFrequencies = [15, 60, 360, 1440, 0];
