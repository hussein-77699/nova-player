import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../models/models.dart';
import '../shared/actions.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';
import 'library_screen.dart';
import 'player_screen.dart';

class HomeScreen extends StatelessWidget {
  final void Function(int tab) goTab;
  const HomeScreen({super.key, required this.goTab});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final accent = accentColors[state.settings.accentIndex % accentColors.length];
    return RefreshIndicator(
      onRefresh: () => state.refreshLibrary(requestIfNeeded: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                accent, const Color(0xFF00B8D9), const Color(0xFF171233),
              ], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const NovaLogo(size: 52),
                const SizedBox(width: 14),
                Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.welcome, style: const TextStyle(color: Colors.white,
                      fontSize: 21, fontWeight: FontWeight.w900)),
                  Text(s.tagline, style: const TextStyle(color: Colors.white70)),
                ])),
                IconButton(
                  tooltip: s.search,
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const SearchScreen())),
                  icon: const Icon(Icons.search, color: Colors.white),
                  style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.18)),
                ),
              ]),
              const SizedBox(height: 14),
              Text(s.welcomeSub,
                  style: const TextStyle(color: Colors.white70, height: 1.4)),
              const SizedBox(height: 16),
              Row(children: [
                _stat(context, Icons.video_library_outlined,
                    '${state.visibleVideos.length}', s.videos),
                const SizedBox(width: 10),
                _stat(context, Icons.folder_outlined,
                    '${state.folders.length}', s.folders),
                const SizedBox(width: 10),
                _stat(context, Icons.storage_outlined,
                    fmtSize(state.totalSize), s.totalSize),
              ]),
            ]),
          ),
          SectionHeader(title: s.quickActions),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: _quick(context, Icons.file_open_outlined,
                  s.openFile, () => openFileAction(context))),
              const SizedBox(width: 10),
              Expanded(child: _quick(context, Icons.cast_outlined,
                  s.streamUrl, () => streamDialog(context))),
              const SizedBox(width: 10),
              Expanded(child: _quick(context, Icons.search, s.search,
                  () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const SearchScreen())))),
            ]),
          ),
          if (state.continueWatching.isNotEmpty) ...[
            SectionHeader(title: s.continueWatching),
            _historyRow(context, state.continueWatching, showProgress: true),
          ],
          if (state.historySorted.isNotEmpty) ...[
            SectionHeader(title: s.recentlyPlayed, seeAllLabel: s.seeAll,
                onSeeAll: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const CollectionScreen(kind: 'history')))),
            _historyRow(context, state.historySorted.take(12).toList()),
          ],
          if (state.recentlyAdded.isNotEmpty) ...[
            SectionHeader(title: s.recentlyAdded, seeAllLabel: s.seeAll,
                onSeeAll: () => goTab(1)),
            _videoRow(context, state.recentlyAdded.take(12).toList()),
          ],
          if (state.favoriteVideos.isNotEmpty) ...[
            SectionHeader(title: s.favorites, seeAllLabel: s.seeAll,
                onSeeAll: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const CollectionScreen(kind: 'favorites')))),
            _videoRow(context, state.favoriteVideos.take(12).toList()),
          ],
          if (state.folders.isNotEmpty) ...[
            SectionHeader(title: s.folders, seeAllLabel: s.seeAll,
                onSeeAll: () => goTab(2)),
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: state.folders.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (ctx, i) {
                  final name = state.folders.keys.elementAt(i);
                  final items = state.folders[name]!;
                  return SizedBox(
                    width: 150,
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => FolderVideosScreen(folder: name))),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Icon(Icons.folder_rounded, color: accent, size: 30),
                            const SizedBox(height: 8),
                            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(s.videosCount(items.length),
                                style: TextStyle(color: Theme.of(ctx).hintColor,
                                    fontSize: 12)),
                          ]),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (state.visibleVideos.isEmpty && state.status == LibraryStatus.ready)
            Padding(
              padding: const EdgeInsets.only(top: 30),
              child: EmptyState(icon: Icons.video_library_outlined,
                  title: s.noVideos, subtitle: s.noVideosSub,
                  actionLabel: s.openFile,
                  onAction: () => openFileAction(context)),
            ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, IconData icon, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white,
              fontWeight: FontWeight.w900, fontSize: 15)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _quick(BuildContext context, IconData icon, String label,
      VoidCallback onTap) {
    final accent = Theme.of(context).colorScheme.primary;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(children: [
            Icon(icon, color: accent, size: 28),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  Widget _videoRow(BuildContext context, List<VideoItem> items) {
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (ctx, i) => _VideoCard(video: items[i],
            onTap: () => openPlayer(context, items, i)),
      ),
    );
  }

  Widget _historyRow(BuildContext context, List<HistoryEntry> entries,
      {bool showProgress = false}) {
    final state = context.read<AppState>();
    final items = entries.map((e) => state.byKey(e.videoKey))
        .whereType<VideoItem>().toList();
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (ctx, i) {
          final entry = entries.firstWhere((e) => e.videoKey == items[i].key,
              orElse: () => entries[i]);
          return _VideoCard(video: items[i],
              progress: showProgress ? entry.progress : null,
              onTap: () => openPlayer(context, items, i));
        },
      ),
    );
  }
}

class _VideoCard extends StatelessWidget {
  final VideoItem video;
  final VoidCallback onTap;
  final double? progress;
  const _VideoCard({required this.video, required this.onTap, this.progress});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 196,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            onLongPress: () => videoMenu(context, video, onPlay: onTap),
            child: VideoThumb(video: video, width: 196, height: 110),
          ),
          PositionedDirectional(end: 8, bottom: 8,
              child: DurationBadge(durationMs: video.durationMs)),
          if (progress != null)
            Positioned(left: 0, right: 0, bottom: 0,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: LinearProgressIndicator(value: progress,
                    color: Theme.of(context).colorScheme.primary,
                    backgroundColor: Colors.black45, minHeight: 4),
              )),
        ]),
        const SizedBox(height: 8),
        Text(video.name, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      ]),
    );
  }
}
