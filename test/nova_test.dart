import 'package:flutter_test/flutter_test.dart';
import 'package:nova_player/core/player_logic.dart';
import 'package:nova_player/core/utils.dart';
import 'package:nova_player/models/models.dart';
import 'package:nova_player/services/subtitle_parser.dart';
import 'package:nova_player/services/vault_auth.dart';

void main() {
  v110Tests();
  group('SubtitleParser SRT', () {
    const srt = '''
1
00:00:01,000 --> 00:00:03,500
Hello world

2
00:00:04,000 --> 00:00:06,000
مرحباً بالعالم
سطر ثانٍ

3
00:01:00,250 --> 00:01:02,000
<i>Styled</i> text
''';
    test('parses cues incl Arabic', () {
      final cues = SubtitleParser.parse(srt);
      expect(cues.length, 3);
      expect(cues[0].text, 'Hello world');
      expect(cues[1].text, contains('مرحباً'));
      expect(cues[2].text, 'Styled text');
      expect(cues[2].start, const Duration(minutes: 1, milliseconds: 250));
    });
    test('cueAt with offset', () {
      final cues = SubtitleParser.parse(srt);
      expect(SubtitleParser.cueAt(cues, const Duration(seconds: 2),
          Duration.zero)?.text, 'Hello world');
      expect(SubtitleParser.cueAt(cues, const Duration(seconds: 2),
          const Duration(seconds: 2)), isNull);
      expect(SubtitleParser.cueAt(cues, const Duration(seconds: 4),
          const Duration(seconds: 1))?.text, 'Hello world');
      expect(SubtitleParser.cueAt(cues, const Duration(seconds: 30),
          Duration.zero), isNull);
    });
  });

  group('SubtitleParser VTT', () {
    const vtt = '''
WEBVTT

00:00.500 --> 00:02.000
First cue

cue-2
00:03.000 --> 00:04.500 align:center
Second <b>cue</b>
''';
    test('parses short timestamps and strips tags', () {
      final cues = SubtitleParser.parse(vtt);
      expect(cues.length, 2);
      expect(cues[0].start, const Duration(milliseconds: 500));
      expect(cues[1].text, 'Second cue');
    });
    test('empty/garbage input yields no cues', () {
      expect(SubtitleParser.parse(''), isEmpty);
      expect(SubtitleParser.parse('not subtitles'), isEmpty);
    });
  });

  group('formatting', () {
    test('duration', () {
      expect(fmtDuration(const Duration(seconds: 65)), '01:05');
      expect(fmtDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
          '1:02:03');
      expect(fmtDuration(Duration.zero), '00:00');
    });
    test('size', () {
      expect(fmtSize(512), '512 B');
      expect(fmtSize(1536), '1.5 KB');
      expect(fmtSize(5 * 1024 * 1024), '5.0 MB');
      expect(fmtSize(2 * 1024 * 1024 * 1024), '2.0 GB');
    });
    test('ext', () {
      expect(extOf('movie.MKV'), 'mkv');
      expect(extOf('noext'), '');
    });
  });

  group('models JSON round-trip', () {
    test('VideoItem', () {
      const v = VideoItem(id: 7, name: 'a.mp4', path: '/x/a.mp4',
          uri: 'content://x/7', durationMs: 60000, size: 1234,
          folder: 'Movies', width: 1920, height: 1080);
      final back = VideoItem.fromJson(v.toJson());
      expect(back.key, v.key);
      expect(back.resolution, '1920×1080');
      expect(back.duration, const Duration(minutes: 1));
    });
    test('Playlist + HistoryEntry progress', () {
      final p = Playlist(id: '1', name: 'Fav', videoKeys: ['a', 'b']);
      expect(Playlist.fromJson(p.toJson()).videoKeys, ['a', 'b']);
      final h = HistoryEntry(videoKey: 'a', videoJson: const {},
          positionMs: 30000, durationMs: 60000, playCount: 3);
      expect(h.progress, 0.5);
      expect(h.finished, isFalse);
      h.positionMs = 59000;
      expect(h.finished, isTrue);
      expect(HistoryEntry.fromJson(h.toJson()).playCount, 3);
    });
    test('settings round-trip', () {
      final s = AppSettings()
        ..language = 'en'
        ..excludedFolders = ['WhatsApp']
        ..subtitleOffsetMs = 500;
      final back = AppSettings()..loadJson(s.toJson());
      expect(back.language, 'en');
      expect(back.excludedFolders, ['WhatsApp']);
      expect(back.subtitleOffsetMs, 500);
    });
  });
}

void v110Tests() {
  group('hold-to-speed', () {
    test('2x normally, 3x when already fast', () {
      expect(holdSpeedFor(0.5), 2.0);
      expect(holdSpeedFor(1.0), 2.0);
      expect(holdSpeedFor(1.5), 2.0);
      expect(holdSpeedFor(2.0), 3.0);
    });
  });

  group('gentle swipe seek', () {
    const hourMs = 60 * 60 * 1000;
    test('small movement moves only a few seconds', () {
      final d = swipeSeekDeltaMs(dxFraction: 0.05, durationMs: hourMs);
      expect(d, greaterThan(0));
      expect(d, lessThan(3000));
    });
    test('full-width swipe is capped, never minutes', () {
      final d = swipeSeekDeltaMs(dxFraction: 1.0, durationMs: hourMs);
      expect(d, lessThanOrEqualTo(45000));
      expect(d, greaterThan(20000));
    });
    test('sign follows swipe direction', () {
      expect(swipeSeekDeltaMs(dxFraction: -0.2, durationMs: hourMs),
          lessThan(0));
      expect(swipeSeekDeltaMs(dxFraction: 0, durationMs: hourMs), 0);
    });
    test('short videos get a smaller cap', () {
      final d = swipeSeekDeltaMs(dxFraction: 1.0, durationMs: 60000);
      expect(d, lessThanOrEqualTo(10000));
    });
    test('fast flick boosts modestly but stays capped', () {
      final slow = swipeSeekDeltaMs(dxFraction: 0.5, durationMs: hourMs);
      final fast = swipeSeekDeltaMs(
          dxFraction: 0.5, durationMs: hourMs, velocityFractionPerSec: 2);
      expect(fast, greaterThan(slow));
      expect(fast, lessThanOrEqualTo(45000 * 1.4));
    });
  });

  group('hidden filtering', () {
    test('by key and by folder', () {
      expect(isHiddenVideo(key: 'a', folder: 'Movies',
          hiddenKeys: {'a'}, hiddenFolders: {}), isTrue);
      expect(isHiddenVideo(key: 'b', folder: 'Private',
          hiddenKeys: {}, hiddenFolders: {'Private'}), isTrue);
      expect(isHiddenVideo(key: 'b', folder: 'Movies',
          hiddenKeys: {'a'}, hiddenFolders: {'Private'}), isFalse);
      expect(isHiddenVideo(key: 'b', folder: '',
          hiddenKeys: {}, hiddenFolders: {''}), isFalse);
    });
  });

  group('vault password hashing', () {
    test('verify accepts correct, rejects wrong', () {
      final salt = VaultAuth.newSalt();
      final hash = VaultAuth.hashPassword('1234', salt);
      expect(VaultAuth.verify('1234', salt, hash), isTrue);
      expect(VaultAuth.verify('9999', salt, hash), isFalse);
      expect(hash, isNot(contains('1234')));
    });
    test('different salts give different hashes', () {
      final a = VaultAuth.hashPassword('1234', VaultAuth.newSalt());
      final b = VaultAuth.hashPassword('1234', VaultAuth.newSalt());
      expect(a, isNot(b));
    });
  });
}
