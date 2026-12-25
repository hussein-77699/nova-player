import 'package:flutter_test/flutter_test.dart';
import 'package:nova_player/core/notification_logic.dart';
import 'package:nova_player/models/models.dart';

void main() {
  group('new-video diff / baseline', () {
    test('baseline library produces no new videos', () {
      final known = {1, 2, 3};
      expect(diffNewVideoIds(known, [3, 2, 1]), isEmpty);
    });

    test('one added video is detected', () {
      expect(diffNewVideoIds({1, 2}, [3, 2, 1]), [3]);
    });

    test('two added videos keep newest-first order', () {
      expect(diffNewVideoIds({1}, [5, 4, 1]), [5, 4]);
    });

    test('deleted videos are not reported as new', () {
      expect(diffNewVideoIds({1, 2, 3}, [3, 1]), isEmpty);
    });
  });

  group('privacy filtering', () {
    test('hidden video is suppressed', () {
      expect(
        isNotificationSuppressed(
          id: 7, folder: 'Camera', hiddenIds: {7},
          hiddenFolders: {}, excludedFolders: [],
        ),
        isTrue,
      );
    });

    test('hidden and excluded folders are suppressed', () {
      expect(
        isNotificationSuppressed(
          id: 8, folder: 'Private', hiddenIds: {},
          hiddenFolders: {'Private'}, excludedFolders: [],
        ),
        isTrue,
      );
      expect(
        isNotificationSuppressed(
          id: 9, folder: 'Downloads', hiddenIds: {},
          hiddenFolders: {}, excludedFolders: ['Downloads'],
        ),
        isTrue,
      );
    });

    test('normal video is not suppressed', () {
      expect(
        isNotificationSuppressed(
          id: 10, folder: 'Camera', hiddenIds: {7},
          hiddenFolders: {'Private'}, excludedFolders: ['Downloads'],
        ),
        isFalse,
      );
    });

    test('hidden ids are parsed from vault keys', () {
      expect(
        hiddenIdsFromKeys({
          'id:42:content://media/external/video/media/42',
          'stream:https://example.com/a.m3u8',
        }),
        {42},
      );
    });
  });

  group('count-aware message', () {
    test('one video: name in body (Arabic)', () {
      final m = buildNewVideosMessage(['رحلة البحر'], ar: true,
          singleSubtitle: 'Camera • 1:30');
      expect(m.title, 'فيديو جديد');
      expect(m.body, contains('رحلة البحر'));
      expect(m.body, contains('Camera'));
    });

    test('two videos: both names (Arabic)', () {
      final m = buildNewVideosMessage(['أ', 'ب'], ar: true);
      expect(m.title, 'فيديوهان جديدان');
      expect(m.body, contains('أ'));
      expect(m.body, contains('ب'));
    });

    test('many videos: count title + capped list with +X more', () {
      final names = [for (var i = 1; i <= 8; i++) 'v$i'];
      final m = buildNewVideosMessage(names, ar: true);
      expect(m.title, contains('8'));
      expect(m.lines.length, 6); // 5 names + "+3 أخرى"
      expect(m.lines.last, '+3 أخرى');
    });

    test('english variants', () {
      expect(buildNewVideosMessage(['a'], ar: false).title, 'New video');
      expect(buildNewVideosMessage(['a', 'b'], ar: false).title,
          '2 new videos');
      expect(
          buildNewVideosMessage(['a', 'b', 'c'], ar: false).title,
          '3 new videos added');
    });
  });

  group('quiet hours', () {
    test('wrapping window 23:00-07:00', () {
      expect(isQuietTime(23 * 60 + 30, 23 * 60, 7 * 60), isTrue);
      expect(isQuietTime(3 * 60, 23 * 60, 7 * 60), isTrue);
      expect(isQuietTime(12 * 60, 23 * 60, 7 * 60), isFalse);
      expect(isQuietTime(7 * 60, 23 * 60, 7 * 60), isFalse);
    });

    test('same-day window and disabled window', () {
      expect(isQuietTime(13 * 60, 12 * 60, 14 * 60), isTrue);
      expect(isQuietTime(15 * 60, 12 * 60, 14 * 60), isFalse);
      expect(isQuietTime(12 * 60, 12 * 60, 12 * 60), isFalse);
    });

    test('minutes until quiet end', () {
      expect(minutesUntilQuietEnd(23 * 60 + 30, 23 * 60, 7 * 60), 450);
      expect(minutesUntilQuietEnd(6 * 60, 23 * 60, 7 * 60), 60);
      expect(minutesUntilQuietEnd(12 * 60, 23 * 60, 7 * 60), 0);
    });
  });

  group('settings persistence', () {
    test('notification settings round-trip with defaults', () {
      final s = AppSettings();
      expect(s.notifEnabled, isTrue);
      expect(s.notifFrequencyMinutes, 60);
      s.notifFrequencyMinutes = 15;
      s.quietHoursEnabled = true;
      s.quietStartMinutes = 22 * 60;
      final restored = AppSettings()..loadJson(s.toJson());
      expect(restored.notifFrequencyMinutes, 15);
      expect(restored.quietHoursEnabled, isTrue);
      expect(restored.quietStartMinutes, 22 * 60);
      expect(restored.quietEndMinutes, 7 * 60);
    });

    test('old v1.1 settings JSON loads with notification defaults', () {
      final restored = AppSettings()
        ..loadJson({'language': 'ar', 'onboarded': true});
      expect(restored.notifEnabled, isTrue);
      expect(restored.notifOnlyWhenClosed, isTrue);
      expect(restored.notifPrompted, isFalse);
    });
  });
}
