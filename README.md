![NOVA PLAYER](cover.svg)

# NOVA PLAYER

مشغّل فيديو احترافي لأندرويد — Premium professional Android video player built with Flutter.

- **Package:** `com.novaplayer.app` · **Version:** 1.2.0 (3) · **minSdk:** 24
- **Engine:** official `video_player` (AndroidX Media3/ExoPlayer, hardware accelerated)
- **State:** provider + ChangeNotifier · **Persistence:** shared_preferences (JSON)
- **Languages:** Arabic (RTL, default) + English (LTR), switchable in Settings

## Features

- Splash + onboarding with permission explanation; runtime permission flow
  (`READ_MEDIA_VIDEO` on Android 13+, `READ_EXTERNAL_STORAGE` ≤32) with
  denied/empty/error states, retry and open-system-settings.
- Bottom navigation: Home, Videos, Folders, Playlists, Settings.
  Material 3, premium dark theme (default) + light + system, 6 accent colors.
- Local library via Android MediaStore (Kotlin platform channel): title, path/URI,
  duration, size, dates, folder/bucket, resolution, MIME. Thumbnails via
  `ContentResolver.loadThumbnail`, cached on disk. Grid/list, pull-to-refresh,
  sort (name/date/duration/size, asc/desc), file-type filter, multi-select
  (favorite / add to playlist / delete with confirmation), video details,
  rename/delete via MediaStore with honest error reporting.
- Home dashboard: welcome header + library stats, quick actions (open file via
  SAF, stream URL, search), continue watching with progress, recently played,
  recently added, favorites, folders preview.
- Search: instant, by name/folder, persisted search history, most-played list.
- Player: play/pause, seek bar with buffered indicator, current/total time,
  ±10s buttons, configurable double-tap seek, playback speed 0.25–2x,
  fullscreen/orientation toggle + immersive mode, aspect modes
  (fit/fill/stretch/16:9/4:3), pinch zoom, repeat off/one/all,
  next/previous queue navigation, lock controls, auto-hide controls,
  resume position (persisted, cleared when finished), loading + error states
  with retry. Gestures: left swipe = brightness, right swipe = system volume,
  horizontal swipe = seek with preview, double-tap sides = seek, tap = controls.
- Subtitles: external SRT + WebVTT parser (unit-tested, Arabic cues supported),
  sidecar auto-detection (same basename `.srt`/`.vtt`), manual file selection,
  on/off, sync offset ±10s, font size, color, background opacity, position.
- Audio: system volume control (gesture + sheet).
- Playlists: create/rename/delete, add/remove videos, play as queue;
  built-in Favorites, History, Most Played collections.
- Network streaming: validated http/https URL dialog with optional custom
  HTTP headers; HLS (.m3u8) and DASH (.mpd) via ExoPlayer.
- Picture-in-Picture (native `enterPictureInPictureMode`, manifest support).
- Settings (all persisted, all functional): language, theme, accent, startup
  tab, default speed, auto-resume, auto-rotate, gestures, double-tap seconds,
  subtitle defaults, library sort/layout defaults, thumbnails on/off,
  excluded folders, thumbnail cache size + clear, device storage info,
  About (version, privacy, open-source licenses, feedback).
- Original app icon (adaptive + legacy densities) and branded splash.

## What's new in 1.1.0 (from on-device feedback)

- Press-and-hold on the video temporarily speeds playback to 2x (3x if the
  chosen speed is already 2x+), with an on-screen indicator; releasing
  restores the exact previous speed.
- Single tap in the center of the screen plays/pauses (with icon flash);
  taps elsewhere toggle the controls. Double-tap left/right thirds seek,
  center third plays/pauses.
- Progress bar always runs left-to-right, including in Arabic RTL.
- Screen stays on while a video is playing (`FLAG_KEEP_SCREEN_ON`); normal
  timeout applies when paused or after leaving the player.
- Leaving the player always restores free rotation for the whole app.
- Delete is surfaced in grid/list menus, the details sheet and multi-select,
  and uses the Android 11+ system consent dialog
  (`MediaStore.createDeleteRequest`) so deleting media the app does not own
  actually works.
- Hide videos/folders: hidden items disappear from Home, Videos, Folders,
  Search, playlists, favorites and history. The protected **Hidden** section
  (Settings > Privacy, or Playlists) requires fingerprint/face
  (Android platform BiometricPrompt, API 28+) or an app password on every
  open. The password is stored only as a salted, iterated SHA-256 hash and
  cannot be recovered if forgotten. Unhide and change-password inside.
- Gentle swipe seek: small drags move a few seconds; a full-screen-width
  swipe is capped (10-45s depending on video length) instead of jumping
  minutes. Preview shows the signed delta and target time.
- New app icon (glowing gradient play triangle + nova orbit ring) and a
  proper branded splash (native launch screen + animated in-app splash).
- Opens `video/*` VIEW intents from other apps.

## What's new in 1.2.0 — advanced notification system

- **New-video alerts (count-aware):** when videos are added to the device,
  one notification arrives in the app's chosen language (Arabic/English):
  1 video by name (with folder, duration, thumbnail and a Play action),
  2 videos by both names, 3+ as "N new videos added" with an inbox list
  (capped, "+X more"). A single notification ID is reused, so repeated
  checks replace rather than stack. Tapping a single-video notification
  opens that video in the player; tapping a multi-video one opens the
  Videos tab sorted by recently added.
- **Detection:** a baseline of known MediaStore video IDs is recorded when
  the feature is first enabled, so the existing library never floods
  notifications. Afterwards, ID-diff checks run periodically in the
  background via WorkManager (user-selectable: every 15 min / hourly /
  6 hours / daily / app-open only), immediately via a MediaStore
  ContentObserver while the app process is alive (debounced), and on app
  resume. All paths dedupe through the known-ID set; deleted IDs are
  pruned. Dismissing a notification never re-notifies the same videos.
- **Privacy:** hidden videos/folders and excluded folders are mirrored to
  native storage and never trigger notifications; additions inside them are
  marked known so unhiding later stays silent.
- **Settings (Settings > Notifications, all functional):** master switch,
  new-video alerts toggle, `POST_NOTIFICATIONS` permission state with
  grant/open-system-settings, background check frequency, "notify only
  when the app is closed" (library refreshes silently while open; held
  alerts flush when the app leaves the foreground), quiet hours with
  start/end pickers (alerts are deferred and sent after the window via a
  one-time worker), test notification button, check-now button, last-check
  time + known-videos count, reset-known-list (re-baseline), notification
  channel settings (sound/vibration), and battery-settings shortcut with an
  explanation of Android background delays. A one-time gentle prompt offers
  to enable alerts on first launch of 1.2.0.
- Dedicated notification channel "فيديوهات جديدة / New videos" with brand
  color and app icon; default importance (no heads-up spam unless the user
  raises it in system channel settings).

## Honest limitations

- **Embedded subtitle/audio track selection and equalizer are not available**
  through the `video_player` plugin; the player says so instead of faking it.
  External SRT/VTT subtitles are fully supported.
- **No background playback / media-playback notification controls** in this
  build (the `video_player` engine does not support them); the 1.2.0
  notification system covers new-video alerts and test notifications only.
- **New-video alerts are near-real-time, not instant, when the app is fully
  closed:** WorkManager's minimum periodic interval is 15 minutes and OEM
  battery optimization can delay background checks further. While the app
  process is alive, the ContentObserver path detects additions within
  seconds. If alerts arrive late, allow the app to run without battery
  restrictions (Settings > Notifications > Battery settings).
- Codec support depends on the device/ExoPlayer decoders (MP4/MKV/MOV/WebM/
  3GP/TS containers play when their codecs are supported; AVI is generally
  not supported by ExoPlayer). Playback failures show a clear error + retry.
- Rename of MediaStore items can be blocked by Android scoped-storage rules
  on some devices; failures are reported, not hidden. Delete uses the system
  consent dialog on Android 11+.
- Biometric unlock needs Android 9+ (API 28) with an enrolled fingerprint/
  face; otherwise the app-password path is used. The vault password cannot
  be recovered if forgotten (only a salted hash is stored).
- The release APK is signed with a fixed debug-grade key kept in the project
  (`android/nova-debug.keystore`) so it installs directly and every future
  build installs as an update over the previous one. It is not Play-Store
  signing. Note: the v1.0.0 build used a different debug key that was lost,
  so v1.1.0 requires uninstalling v1.0.0 first (one time; app settings/
  favorites/history reset, videos unaffected).
- v1.0.0 was tested by the user on a Galaxy S20 FE 5G; the 1.1.0 changes
  above come from that feedback. The 1.2.0 build was analyzed (0 errors/
  warnings) and unit-tested in a VM (36 tests) without a device/emulator,
  so the notification permission flow, background detection timing, quiet
  hours and tap-to-play still need on-device confirmation.
- v1.2.0 is signed with the same key as v1.1.0 and installs as an in-place
  update over it, keeping app data.

## Build

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# optional split APKs:
flutter build apk --release --split-per-abi
```

APK output: `build/app/outputs/flutter-apk/app-release.apk`

## Structure

```
lib/
  main.dart            app entry, theme + RTL/LTR wiring
  core/                theme, localization (ar/en), formatting utils
  models/              VideoItem, Playlist, HistoryEntry, AppSettings
  services/            MediaStore platform channel, SRT/VTT parser
  state/               AppState (library, favorites, playlists, history)
  shared/              widgets, dialogs/actions
  features/            home, library/folders/search, playlists, player,
                       settings, shell (splash/onboarding/permission/nav)
android/.../MainActivity.kt   MediaStore, thumbnails, SAF picker,
                              permissions, brightness/volume, PiP channels
test/nova_test.dart    unit tests
```
