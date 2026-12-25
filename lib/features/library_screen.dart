import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/utils.dart';
import '../models/models.dart';
import '../shared/actions.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';
import 'player_screen.dart';

/// Reusable video collection view: sort, type filter, grid/list, multi-select.
class VideoCollectionView extends StatefulWidget {
  final List<VideoItem> items;
  final String emptyTitle, emptySubtitle;
  final Playlist? fromPlaylist;
  final bool inVault;
  const VideoCollectionView({super.key, required this.items,
      required this.emptyTitle, required this.emptySubtitle, this.fromPlaylist,
      this.inVault = false});
  @override
  State<VideoCollectionView> createState() => _VideoCollectionViewState();
}

class _VideoCollectionViewState extends State<VideoCollectionView> {
  SortField? _field;
  bool? _asc;
  bool? _grid;
  String? _typeFilter;
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final field = _field ?? state.defaultSortField;
    final asc = _asc ?? state.settings.sortAsc;
    final grid = _grid ?? state.settings.gridLayout;
    final types = widget.items.map((v) => v.ext).where((e) => e.isNotEmpty)
        .toSet().toList()..sort();
    var items = _typeFilter == null
        ? widget.items
        : widget.items.where((v) => v.ext == _typeFilter).toList();
    items = state.sorted(items, field, asc);
    final selecting = _selected.isNotEmpty;

    if (widget.items.isEmpty) {
      return EmptyState(icon: Icons.video_library_outlined,
          title: widget.emptyTitle, subtitle: widget.emptySubtitle);
    }
    return Column(children: [
      if (selecting)
        Material(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Row(children: [
            IconButton(icon: const Icon(Icons.close),
                onPressed: () => setState(_selected.clear)),
            Expanded(child: Text('${_selected.length} ${s.selected}',
                style: const TextStyle(fontWeight: FontWeight.w800))),
            IconButton(tooltip: s.addFavorite, icon: const Icon(Icons.favorite_border),
                onPressed: () async {
                  for (final v in items.where((v) => _selected.contains(v.key))) {
                    if (!state.isFavorite(v)) await state.toggleFavorite(v);
                  }
                  setState(_selected.clear);
                  if (context.mounted) snack(context, s.addedToFavorites);
                }),
            IconButton(tooltip: s.addToPlaylist,
                icon: const Icon(Icons.playlist_add),
                onPressed: () async {
                  final sel = items.where((v) => _selected.contains(v.key)).toList();
                  await addToPlaylistDialog(context, sel);
                  setState(_selected.clear);
                }),
            IconButton(
                tooltip: widget.inVault ? s.unhide : s.hide,
                icon: Icon(widget.inVault
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () async {
                  final sel = items.where((v) => _selected.contains(v.key)).toList();
                  if (widget.inVault) {
                    for (final v in sel) { await state.unhideVideo(v); }
                    if (context.mounted) snack(context, s.itemUnhidden);
                  } else if (await ensureVaultPassword(context)) {
                    for (final v in sel) { await state.hideVideo(v); }
                    if (context.mounted) snack(context, s.itemHidden);
                  }
                  setState(_selected.clear);
                }),
            IconButton(tooltip: s.delete, icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final sel = items.where((v) => _selected.contains(v.key)).toList();
                  await deleteVideosAction(context, sel);
                  setState(_selected.clear);
                }),
          ]),
        )
      else
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(children: [
            PopupMenuButton<SortField>(
              tooltip: s.sortBy,
              initialValue: field,
              onSelected: (f) => setState(() => _field = f),
              itemBuilder: (_) => [
                PopupMenuItem(value: SortField.name, child: Text(s.sortName)),
                PopupMenuItem(value: SortField.date, child: Text(s.sortDate)),
                PopupMenuItem(value: SortField.duration, child: Text(s.sortDuration)),
                PopupMenuItem(value: SortField.size, child: Text(s.sortSize)),
              ],
              child: Chip(avatar: const Icon(Icons.sort, size: 18),
                  label: Text('${s.sortBy}: ${switch (field) {
                    SortField.name => s.sortName,
                    SortField.date => s.sortDate,
                    SortField.duration => s.sortDuration,
                    SortField.size => s.sortSize,
                  }}')),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: Icon(asc ? Icons.arrow_upward : Icons.arrow_downward, size: 18),
              label: Text(asc ? s.ascending : s.descending),
              onPressed: () => setState(() => _asc = !asc),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: Icon(grid ? Icons.view_list : Icons.grid_view, size: 18),
              label: Text(grid ? s.list : s.grid),
              onPressed: () => setState(() => _grid = !grid),
            ),
            if (types.length > 1) ...[
              const SizedBox(width: 8),
              PopupMenuButton<String?>(
                initialValue: _typeFilter,
                onSelected: (t) => setState(() => _typeFilter = t),
                itemBuilder: (_) => [
                  PopupMenuItem(value: null, child: Text(s.allTypes)),
                  for (final t in types)
                    PopupMenuItem(value: t, child: Text(t.toUpperCase())),
                ],
                child: Chip(avatar: const Icon(Icons.filter_list, size: 18),
                    label: Text(_typeFilter?.toUpperCase() ?? s.allTypes)),
              ),
            ],
          ]),
        ),
      Expanded(
        child: items.isEmpty
            ? EmptyState(icon: Icons.search_off, title: s.noResults, subtitle: '')
            : grid ? _buildGrid(context, items) : _buildList(context, items),
      ),
    ]);
  }

  void _tap(BuildContext context, List<VideoItem> items, int i) {
    if (_selected.isNotEmpty) {
      setState(() {
        if (!_selected.remove(items[i].key)) _selected.add(items[i].key);
      });
    } else {
      openPlayer(context, items, i);
    }
  }

  void _longPress(VideoItem v) {
    setState(() {
      if (!_selected.remove(v.key)) _selected.add(v.key);
    });
  }

  Widget _buildGrid(BuildContext context, List<VideoItem> items) {
    final state = context.read<AppState>();
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 230, mainAxisSpacing: 14, crossAxisSpacing: 14,
          childAspectRatio: 0.92),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final v = items[i];
        final selected = _selected.contains(v.key);
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _tap(context, items, i),
            onLongPress: () => _longPress(v),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Stack(fit: StackFit.expand, children: [
                  VideoThumb(video: v, radius: 0),
                  PositionedDirectional(end: 8, bottom: 8,
                      child: DurationBadge(durationMs: v.durationMs)),
                  if (state.isFavorite(v))
                    const PositionedDirectional(start: 8, top: 8,
                        child: Icon(Icons.favorite, color: Colors.pinkAccent, size: 20)),
                  PositionedDirectional(
                    end: 2, top: 2,
                    child: IconButton(
                      tooltip: state.s.details,
                      icon: const Icon(Icons.more_vert, color: Colors.white),
                      style: IconButton.styleFrom(
                          backgroundColor:
                              Colors.black.withValues(alpha: 0.35)),
                      onPressed: () => videoMenu(context, v,
                          onPlay: () => openPlayer(context, items, i),
                          fromPlaylist: widget.fromPlaylist,
                          inVault: widget.inVault),
                    ),
                  ),
                  if (selected)
                    Container(color: Theme.of(ctx).colorScheme.primary
                        .withValues(alpha: 0.35),
                        child: const Center(child: Icon(Icons.check_circle,
                            color: Colors.white, size: 40))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 4),
                  Text('${fmtSize(v.size)} • ${v.ext.toUpperCase()}',
                      style: TextStyle(color: Theme.of(ctx).hintColor, fontSize: 12)),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _buildList(BuildContext context, List<VideoItem> items) {
    final state = context.read<AppState>();
    final s = state.s;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final v = items[i];
        final selected = _selected.contains(v.key);
        return ListTile(
          leading: Stack(children: [
            VideoThumb(video: v, width: 96, height: 56, radius: 12),
            if (selected)
              Positioned.fill(child: Container(
                decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.primary.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.check_circle, color: Colors.white),
              )),
          ]),
          title: Text(v.name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
              '${fmtDuration(v.duration)} • ${fmtSize(v.size)} • ${v.folder}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (state.isFavorite(v))
              const Icon(Icons.favorite, color: Colors.pinkAccent, size: 20),
            IconButton(
              tooltip: s.details,
              icon: const Icon(Icons.more_vert),
              onPressed: () => videoMenu(context, v,
                  onPlay: () => openPlayer(context, items, i),
                  fromPlaylist: widget.fromPlaylist,
                  inVault: widget.inVault),
            ),
          ]),
          onTap: () => _tap(context, items, i),
          onLongPress: () => _longPress(v),
        );
      },
    );
  }
}

class VideosScreen extends StatelessWidget {
  const VideosScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    return RefreshIndicator(
      onRefresh: () => state.refreshLibrary(requestIfNeeded: false),
      child: VideoCollectionView(
        items: state.visibleVideos,
        emptyTitle: s.noVideos, emptySubtitle: s.noVideosSub,
      ),
    );
  }
}

class FoldersScreen extends StatelessWidget {
  const FoldersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final folders = state.folders;
    if (folders.isEmpty) {
      return EmptyState(icon: Icons.folder_outlined,
          title: s.noVideos, subtitle: s.noVideosSub);
    }
    final names = folders.keys.toList()..sort();
    return RefreshIndicator(
      onRefresh: () => state.refreshLibrary(requestIfNeeded: false),
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220, mainAxisSpacing: 14, crossAxisSpacing: 14,
            childAspectRatio: 1.15),
        itemCount: names.length,
        itemBuilder: (ctx, i) {
          final name = names[i];
          final items = folders[name]!;
          final size = items.fold(0, (a, v) => a + v.size);
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => FolderVideosScreen(folder: name))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Stack(fit: StackFit.expand, children: [
                  VideoThumb(video: items.first, radius: 0),
                  Container(color: Colors.black.withValues(alpha: 0.25)),
                  const Center(child: Icon(Icons.folder_rounded,
                      color: Colors.white, size: 44)),
                  PositionedDirectional(
                    end: 2, top: 2,
                    child: PopupMenuButton<String>(
                      tooltip: s.hideFolder,
                      icon: const Icon(Icons.more_vert, color: Colors.white),
                      onSelected: (v) {
                        if (v == 'hide') hideFolderAction(context, name);
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'hide',
                          child: Row(children: [
                            const Icon(Icons.visibility_off_outlined),
                            const SizedBox(width: 10),
                            Text(s.hideFolder),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ])),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${s.videosCount(items.length)} • ${fmtSize(size)}',
                        style: TextStyle(color: Theme.of(ctx).hintColor, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class FolderVideosScreen extends StatelessWidget {
  final String folder;
  const FolderVideosScreen({super.key, required this.folder});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    return Scaffold(
      appBar: AppBar(title: Text(folder)),
      body: VideoCollectionView(
        items: state.folders[folder] ?? [],
        emptyTitle: s.noVideos, emptySubtitle: s.noVideosSub,
      ),
    );
  }
}

class CollectionScreen extends StatelessWidget {
  final String kind; // favorites | history | most
  const CollectionScreen({super.key, required this.kind});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final (title, items, empty) = switch (kind) {
      'favorites' => (s.favorites, state.favoriteVideos, s.noFavorites),
      'most' => (s.mostPlayed,
          state.mostPlayed.map((e) => state.byKey(e.videoKey))
              .whereType<VideoItem>().toList(), s.noHistory),
      _ => (s.history,
          state.historySorted.map((e) => state.byKey(e.videoKey))
              .whereType<VideoItem>().toList(), s.noHistory),
    };
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: [
        if (kind == 'history' && items.isNotEmpty)
          IconButton(tooltip: s.clearHistory, icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                if (await confirmDialog(context, s.clearHistory, s.clearHistory, s.clear)) {
                  await state.clearHistory();
                }
              }),
      ]),
      body: VideoCollectionView(items: items, emptyTitle: empty, emptySubtitle: ''),
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _query = '';
  final _ctrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final results = _query.trim().isEmpty
        ? <VideoItem>[]
        : state.visibleVideos
            .where((v) => v.name.toLowerCase().contains(_query.toLowerCase()) ||
                v.folder.toLowerCase().contains(_query.toLowerCase()))
            .toList();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl, autofocus: true,
          decoration: InputDecoration(hintText: s.searchHint,
              prefixIcon: const Icon(Icons.search)),
          onChanged: (v) => setState(() => _query = v),
          onSubmitted: (v) => state.addSearchHistory(v),
        ),
      ),
      body: _query.trim().isEmpty
          ? ListView(padding: const EdgeInsets.all(16), children: [
              if (state.searchHistory.isNotEmpty) ...[
                Row(children: [
                  Expanded(child: Text(s.searchHistory,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800))),
                  TextButton(onPressed: state.clearSearchHistory,
                      child: Text(s.clear)),
                ]),
                Wrap(spacing: 8, children: [
                  for (final q in state.searchHistory)
                    ActionChip(label: Text(q), onPressed: () {
                      _ctrl.text = q;
                      setState(() => _query = q);
                    }),
                ]),
                const SizedBox(height: 20),
              ],
              if (state.mostPlayed.isNotEmpty) ...[
                Text(s.mostPlayed, style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final e in state.mostPlayed.take(8))
                  if (state.byKey(e.videoKey) != null)
                    ListTile(
                      leading: VideoThumb(video: state.byKey(e.videoKey)!,
                          width: 80, height: 48, radius: 10),
                      title: Text(state.byKey(e.videoKey)!.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${e.playCount}×'),
                      onTap: () => openPlayer(context,
                          [state.byKey(e.videoKey)!], 0),
                    ),
              ],
            ])
          : results.isEmpty
              ? EmptyState(icon: Icons.search_off, title: s.noResults, subtitle: '')
              : VideoCollectionView(items: results,
                  emptyTitle: s.noResults, emptySubtitle: ''),
    );
  }
}
