import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../shared/actions.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';
import 'library_screen.dart';
import 'player_screen.dart';
import 'vault_screen.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    return Stack(children: [
      ListView(padding: const EdgeInsets.all(16), children: [
        _builtIn(context, Icons.favorite, Colors.pinkAccent, s.favorites,
            state.favoriteVideos.length,
            () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const CollectionScreen(kind: 'favorites')))),
        _builtIn(context, Icons.history, Colors.cyan, s.history,
            state.historySorted.length,
            () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const CollectionScreen(kind: 'history')))),
        _builtIn(context, Icons.trending_up, Colors.orange, s.mostPlayed,
            state.mostPlayed.length,
            () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const CollectionScreen(kind: 'most')))),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Colors.deepPurple.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.visibility_off_outlined,
                  color: Colors.deepPurpleAccent),
            ),
            title: Text(s.hidden,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(s.hiddenSub),
            trailing: const Icon(Icons.lock_outline),
            onTap: () => openVault(context),
          ),
        ),
        const SizedBox(height: 18),
        Text(s.playlists, style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (state.playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: EmptyState(icon: Icons.playlist_play, title: s.noPlaylists,
                subtitle: s.noPlaylistsSub, actionLabel: s.newPlaylist,
                onAction: () => createPlaylistDialog(context)),
          )
        else
          for (final p in state.playlists) _playlistCard(context, p),
        const SizedBox(height: 80),
      ]),
      PositionedDirectional(
        end: 18, bottom: 18,
        child: FloatingActionButton.extended(
          onPressed: () => createPlaylistDialog(context),
          icon: const Icon(Icons.add), label: Text(s.newPlaylist),
        ),
      ),
    ]);
  }

  Widget _builtIn(BuildContext context, IconData icon, Color color,
      String title, int count, VoidCallback onTap) {
    final s = context.read<AppState>().s;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(s.videosCount(count)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Widget _playlistCard(BuildContext context, Playlist p) {
    final state = context.read<AppState>();
    final s = state.s;
    final items = state.playlistVideos(p);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => PlaylistDetailScreen(playlist: p))),
        child: Row(children: [
          if (items.isNotEmpty)
            VideoThumb(video: items.first, width: 104, height: 76, radius: 0)
          else
            Container(width: 104, height: 76,
                color: Theme.of(context).colorScheme.primaryContainer,
                child: const Icon(Icons.playlist_play, size: 36)),
          const SizedBox(width: 14),
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Text(s.videosCount(items.length),
                style: TextStyle(color: Theme.of(context).hintColor)),
          ])),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'play' && items.isNotEmpty) openPlayer(context, items, 0);
              if (v == 'rename') createPlaylistDialog(context, existing: p);
              if (v == 'delete') {
                if (await confirmDialog(context, s.confirmDelete,
                    s.deletePlaylistQ(p.name), s.delete)) {
                  await state.deletePlaylist(p);
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'play', child: Text(s.playAll)),
              PopupMenuItem(value: 'rename', child: Text(s.rename)),
              PopupMenuItem(value: 'delete', child: Text(s.delete)),
            ],
          ),
        ]),
      ),
    );
  }
}

class PlaylistDetailScreen extends StatelessWidget {
  final Playlist playlist;
  const PlaylistDetailScreen({super.key, required this.playlist});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final items = state.playlistVideos(playlist);
    return Scaffold(
      appBar: AppBar(title: Text(playlist.name), actions: [
        if (items.isNotEmpty)
          IconButton(tooltip: s.playAll, icon: const Icon(Icons.play_circle_fill),
              onPressed: () => openPlayer(context, items, 0)),
      ]),
      body: VideoCollectionView(items: items, emptyTitle: s.emptyPlaylist,
          emptySubtitle: '', fromPlaylist: playlist),
    );
  }
}
