import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../models/models.dart';
import '../state/app_state.dart';

class VideoThumb extends StatelessWidget {
  final VideoItem video;
  final double? width, height;
  final double radius;
  const VideoThumb({super.key, required this.video, this.width, this.height,
      this.radius = 16});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final accent = accentColors[state.settings.accentIndex % accentColors.length];
    Widget placeholder() => Container(
          width: width, height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              accent.withValues(alpha: 0.55),
              const Color(0xFF0D0A1F),
            ], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: const Center(
              child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 40)),
        );
    if (!state.settings.thumbnails || video.id < 0) return placeholder();
    return FutureBuilder<String?>(
      future: state.media.thumbnail(video.id),
      builder: (context, snap) {
        if (snap.data == null) return placeholder();
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Image.file(File(snap.data!), width: width, height: height,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => placeholder()),
        );
      },
    );
  }
}

class DurationBadge extends StatelessWidget {
  final int durationMs;
  const DurationBadge({super.key, required this.durationMs});
  @override
  Widget build(BuildContext context) {
    if (durationMs <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(8)),
      child: Text(fmtDuration(Duration(milliseconds: durationMs)),
          style: const TextStyle(color: Colors.white, fontSize: 11,
              fontWeight: FontWeight.w600)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  final String? seeAllLabel;
  const SectionHeader({super.key, required this.title, this.onSeeAll,
      this.seeAllLabel});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 12, 10),
      child: Row(children: [
        Expanded(child: Text(title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800))),
        if (onSeeAll != null)
          TextButton(onPressed: onSeeAll, child: Text(seeAllLabel ?? '')),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.icon, required this.title,
      required this.subtitle, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.14)),
            child: Icon(icon, size: 52, color: accent),
          ),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(subtitle, textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).hintColor)),
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ]),
      ),
    );
  }
}

/// Brand mark matching the app icon: glowing gradient play triangle with a
/// tilted nova orbit ring and sparkle, on a deep-space rounded square.
class NovaLogo extends StatelessWidget {
  final double size;
  const NovaLogo({super.key, this.size = 84});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B0B3B), Color(0xFF07031A)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [BoxShadow(
            color: const Color(0xFF7C5CFF).withValues(alpha: 0.45),
            blurRadius: 28, offset: const Offset(0, 10))],
      ),
      child: Stack(alignment: Alignment.center, children: [
        Transform.rotate(
          angle: -0.42,
          child: Container(
            width: size * 0.86, height: size * 0.40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size),
              border: Border.all(
                  color: const Color(0xFF00D1FF).withValues(alpha: 0.85),
                  width: size * 0.035),
            ),
          ),
        ),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xFF00E5FF), Color(0xFF7C5CFF), Color(0xFFFF5CA8)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ).createShader(bounds),
          child: Icon(Icons.play_arrow_rounded,
              color: Colors.white, size: size * 0.62),
        ),
        PositionedDirectional(
          end: size * 0.13, top: size * 0.10,
          child: Icon(Icons.auto_awesome,
              color: const Color(0xFFFFD54F), size: size * 0.20),
        ),
      ]),
    );
  }
}

void snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  ));
}

/// Bottom sheet with video details + actions. Actions handled by caller via callbacks.
Future<void> showVideoDetails(BuildContext context, VideoItem v,
    {required VoidCallback onPlay, VoidCallback? onHide,
    String? hideLabel, VoidCallback? onDelete}) async {
  final state = context.read<AppState>();
  final s = state.s;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Consumer<AppState>(builder: (ctx, st, _) {
      final fav = st.isFavorite(v);
      Widget row(String label, String value) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 130,
                  child: Text(label, style: TextStyle(color: Theme.of(ctx).hintColor))),
              Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 44, height: 5,
                decoration: BoxDecoration(color: Theme.of(ctx).dividerColor,
                    borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 16),
            Row(children: [
              VideoThumb(video: v, width: 110, height: 66),
              const SizedBox(width: 14),
              Expanded(child: Text(v.name, maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(ctx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 10),
            row(s.duration, fmtDuration(v.duration)),
            row(s.size, fmtSize(v.size)),
            row(s.resolution, v.resolution),
            row(s.format, v.ext.toUpperCase()),
            row(s.folder, v.folder.isEmpty ? '—' : v.folder),
            row(s.dateAdded, fmtDate(v.dateAdded)),
            row(s.path, v.path ?? v.uri),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: FilledButton.icon(
                  onPressed: () { Navigator.pop(ctx); onPlay(); },
                  icon: const Icon(Icons.play_arrow_rounded), label: Text(s.play))),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: fav ? s.removeFavorite : s.addFavorite,
                onPressed: () => st.toggleFavorite(v),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                    color: fav ? Colors.pinkAccent : null),
              ),
            ]),
            if (onHide != null || onDelete != null) ...[
              const SizedBox(height: 10),
              Row(children: [
                if (onHide != null)
                  Expanded(child: OutlinedButton.icon(
                      onPressed: () { Navigator.pop(ctx); onHide(); },
                      icon: const Icon(Icons.visibility_off_outlined),
                      label: Text(hideLabel ?? s.hide))),
                if (onHide != null && onDelete != null)
                  const SizedBox(width: 10),
                if (onDelete != null)
                  Expanded(child: OutlinedButton.icon(
                      onPressed: () { Navigator.pop(ctx); onDelete(); },
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent),
                      label: Text(s.delete,
                          style: const TextStyle(color: Colors.redAccent)))),
              ]),
            ],
          ]),
        ),
      );
    }),
  );
}
