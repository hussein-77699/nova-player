import 'dart:math' as math;

/// Pure, unit-testable player/vault logic (no Flutter dependencies).

/// Speed used while the user press-and-holds on the video.
/// 2x normally; 3x if the chosen speed is already 2x or faster.
double holdSpeedFor(double currentSpeed) => currentSpeed >= 2.0 ? 3.0 : 2.0;

/// Maximum seek distance (seconds) for a full-screen-width horizontal swipe.
/// Short videos get a small cap, long videos cap out at 45 seconds, so a
/// swipe never jumps many minutes.
double swipeSeekCapSeconds(int durationMs) {
  if (durationMs <= 0) return 30;
  final durationSec = durationMs / 1000.0;
  return (durationSec / 60).clamp(10.0, 45.0);
}

/// Maps a horizontal swipe to a seek delta in milliseconds.
///
/// [dxFraction] is the total drag distance as a fraction of screen width
/// (negative = swipe left = seek back). The mapping is slightly
/// non-linear so small, slow movements move only a second or two, while a
/// full-width swipe reaches [swipeSeekCapSeconds]. [velocityFractionPerSec]
/// (drag speed in screen-widths per second) adds a modest boost for fast
/// flicks, capped so it can never turn into a huge jump.
int swipeSeekDeltaMs({
  required double dxFraction,
  required int durationMs,
  double velocityFractionPerSec = 0,
}) {
  if (dxFraction == 0) return 0;
  final capSec = swipeSeekCapSeconds(durationMs);
  final sign = dxFraction < 0 ? -1.0 : 1.0;
  final magnitude = math.pow(dxFraction.abs().clamp(0.0, 1.5), 1.15).toDouble();
  final velocityBoost =
      1.0 + velocityFractionPerSec.abs().clamp(0.0, 1.5) * 0.25;
  final seconds = sign * magnitude * capSec * velocityBoost;
  final capped = seconds.clamp(-capSec * 1.4, capSec * 1.4);
  return (capped * 1000).round();
}

/// Whether a video is hidden, either individually or via its folder.
bool isHiddenVideo({
  required String key,
  required String folder,
  required Set<String> hiddenKeys,
  required Set<String> hiddenFolders,
}) =>
    hiddenKeys.contains(key) ||
    (folder.isNotEmpty && hiddenFolders.contains(folder));
