class SubtitleCue {
  final Duration start, end;
  final String text;
  const SubtitleCue(this.start, this.end, this.text);
}

/// Parses SRT and WebVTT subtitle content. Pure Dart, unit-tested.
class SubtitleParser {
  static List<SubtitleCue> parse(String content) {
    final normalized = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final blocks = normalized.split(RegExp(r'\n\s*\n'));
    final cues = <SubtitleCue>[];
    final timeRe = RegExp(
        r'(\d{1,2}):(\d{2}):(\d{2})[.,](\d{1,3})\s*-->\s*(\d{1,2}):(\d{2}):(\d{2})[.,](\d{1,3})');
    final shortRe = RegExp(
        r'(\d{1,2}):(\d{2})[.,](\d{1,3})\s*-->\s*(\d{1,2}):(\d{2})[.,](\d{1,3})');
    for (final block in blocks) {
      final lines = block.trim().split('\n');
      if (lines.isEmpty) continue;
      var idx = lines.indexWhere((l) => l.contains('-->'));
      if (idx < 0) continue;
      final timeLine = lines[idx];
      Duration? start, end;
      final m = timeRe.firstMatch(timeLine);
      if (m != null) {
        start = _dur(m.group(1), m.group(2), m.group(3), m.group(4));
        end = _dur(m.group(5), m.group(6), m.group(7), m.group(8));
      } else {
        final sm = shortRe.firstMatch(timeLine);
        if (sm == null) continue;
        start = _dur('0', sm.group(1), sm.group(2), sm.group(3));
        end = _dur('0', sm.group(4), sm.group(5), sm.group(6));
      }
      final textLines = lines.sublist(idx + 1)
          .map((l) => l.replaceAll(RegExp(r'<[^>]*>'), '').trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (textLines.isEmpty) continue;
      cues.add(SubtitleCue(start, end, textLines.join('\n')));
    }
    cues.sort((a, b) => a.start.compareTo(b.start));
    return cues;
  }

  static Duration _dur(String? h, String? m, String? s, String? ms) {
    final millis = int.parse((ms ?? '0').padRight(3, '0').substring(0, 3));
    return Duration(
        hours: int.parse(h ?? '0'), minutes: int.parse(m ?? '0'),
        seconds: int.parse(s ?? '0'), milliseconds: millis);
  }

  /// Cue active at [position] given sync [offset] (positive = subtitles later).
  static SubtitleCue? cueAt(List<SubtitleCue> cues, Duration position, Duration offset) {
    final t = position - offset;
    // binary search for last cue with start <= t
    var lo = 0, hi = cues.length - 1, found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      if (cues[mid].start <= t) { found = mid; lo = mid + 1; } else { hi = mid - 1; }
    }
    if (found < 0) return null;
    final cue = cues[found];
    return t <= cue.end ? cue : null;
  }
}
