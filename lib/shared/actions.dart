import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../features/player_screen.dart';
import '../state/app_state.dart';
import 'widgets.dart';

Future<void> openFileAction(BuildContext context) async {
  final state = context.read<AppState>();
  try {
    final picked = await state.media.pickFile(['video/*']);
    if (picked == null || !context.mounted) return;
    final v = VideoItem(id: -1, name: picked['name']!, uri: picked['uri']!);
    await openPlayer(context, [v], 0);
  } catch (_) {
    if (context.mounted) snack(context, state.s.error);
  }
}

Future<void> streamDialog(BuildContext context) async {
  final state = context.read<AppState>();
  final s = state.s;
  final urlCtrl = TextEditingController();
  final headersCtrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.streamTitle),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: urlCtrl, keyboardType: TextInputType.url,
              decoration: InputDecoration(hintText: s.streamHint,
                  prefixIcon: const Icon(Icons.link))),
          const SizedBox(height: 10),
          Text(s.streamHelp,
              style: TextStyle(color: Theme.of(ctx).hintColor, fontSize: 12.5)),
          const SizedBox(height: 12),
          TextField(controller: headersCtrl, maxLines: 3,
              decoration: InputDecoration(hintText: s.headersOptional,
                  prefixIcon: const Icon(Icons.http))),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.play)),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final url = urlCtrl.text.trim();
  final uri = Uri.tryParse(url);
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') ||
      uri.host.isEmpty) {
    snack(context, s.invalidUrl);
    return;
  }
  final headers = <String, String>{};
  for (final line in headersCtrl.text.split('\n')) {
    final i = line.indexOf(':');
    if (i > 0) headers[line.substring(0, i).trim()] = line.substring(i + 1).trim();
  }
  final name = uri.pathSegments.isNotEmpty && uri.pathSegments.last.isNotEmpty
      ? uri.pathSegments.last : uri.host;
  final v = VideoItem(id: -1, name: name, uri: url, isStream: true,
      headers: headers.isEmpty ? null : headers);
  await openPlayer(context, [v], 0);
}

Future<void> addToPlaylistDialog(BuildContext context,
    List<VideoItem> items) async {
  final state = context.read<AppState>();
  final s = state.s;
  await showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(s.addToPlaylist,
            style: const TextStyle(fontWeight: FontWeight.w800))),
        for (final p in state.playlists)
          ListTile(
            leading: const Icon(Icons.playlist_play),
            title: Text(p.name),
            subtitle: Text(s.videosCount(state.playlistVideos(p).length)),
            onTap: () async {
              await state.addToPlaylist(p, items);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) snack(context, s.addedToPlaylist);
            },
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: Text(s.newPlaylist),
          onTap: () async {
            Navigator.pop(ctx);
            final p = await createPlaylistDialog(context);
            if (p != null) {
              await state.addToPlaylist(p, items);
              if (context.mounted) snack(context, s.addedToPlaylist);
            }
          },
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

Future<Playlist?> createPlaylistDialog(BuildContext context,
    {Playlist? existing}) async {
  final state = context.read<AppState>();
  final s = state.s;
  final ctrl = TextEditingController(text: existing?.name ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(existing == null ? s.newPlaylist : s.rename),
      content: TextField(controller: ctrl, autofocus: true,
          decoration: InputDecoration(hintText: s.playlistName)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true),
            child: Text(existing == null ? s.create : s.save)),
      ],
    ),
  );
  if (ok != true || ctrl.text.trim().isEmpty) return null;
  if (existing != null) {
    await state.renamePlaylist(existing, ctrl.text.trim());
    return existing;
  }
  return state.createPlaylist(ctrl.text.trim());
}

Future<bool> confirmDialog(BuildContext context, String title, String body,
    String confirmLabel) async {
  final s = context.read<AppState>().s;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: Text(s.cancel)),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(confirmLabel)),
          ],
        ),
      ) ??
      false;
}

Future<void> deleteVideosAction(BuildContext context,
    List<VideoItem> items) async {
  final state = context.read<AppState>();
  final s = state.s;
  final name = items.length == 1 ? items.first.name : s.videosCount(items.length);
  if (!await confirmDialog(context, s.confirmDelete, s.deleteFileQ(name), s.delete)) {
    return;
  }
  var deleted = 0;
  try {
    // Batch delete; Android 11+ shows a system consent dialog for media
    // this app does not own, which is what makes deletion actually work.
    deleted = await state.media.deleteVideos(items.map((v) => v.uri).toList());
  } catch (_) {}
  if (deleted > 0) await state.forgetVideos(items);
  await state.refreshLibrary(requestIfNeeded: false);
  if (context.mounted) {
    snack(context, deleted == items.length ? s.deleted : s.deleteFailed);
  }
}

/// Set/change the vault password. Returns true when a password was saved.
Future<bool> setVaultPasswordDialog(BuildContext context,
    {bool firstTime = false}) async {
  final state = context.read<AppState>();
  final s = state.s;
  final passCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: !firstTime,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(firstTime ? s.vaultSetupTitle : s.changePassword),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (firstTime) ...[
              Text(s.vaultSetupBody,
                  style: TextStyle(color: Theme.of(ctx).hintColor)),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: passCtrl, obscureText: true, autofocus: true,
              decoration: InputDecoration(
                  labelText: s.password,
                  prefixIcon: const Icon(Icons.lock_outline)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmCtrl, obscureText: true,
              decoration: InputDecoration(
                  labelText: s.confirmPassword,
                  prefixIcon: const Icon(Icons.lock_outline)),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: const TextStyle(color: Colors.redAccent)),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel)),
          FilledButton(
            onPressed: () {
              if (passCtrl.text.length < 4) {
                setLocal(() => error = s.passwordTooShort);
              } else if (passCtrl.text != confirmCtrl.text) {
                setLocal(() => error = s.passwordsDontMatch);
              } else {
                Navigator.pop(ctx, true);
              }
            },
            child: Text(s.setPassword),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return false;
  await state.setVaultPassword(passCtrl.text);
  if (context.mounted) snack(context, s.passwordSet);
  return true;
}

/// The vault must never be unprotected: hiding requires a password first.
Future<bool> ensureVaultPassword(BuildContext context) async {
  final state = context.read<AppState>();
  if (state.hasVaultPassword) return true;
  snack(context, state.s.hideNeedsPassword);
  return setVaultPasswordDialog(context, firstTime: true);
}

Future<void> hideVideoAction(BuildContext context, VideoItem v) async {
  final state = context.read<AppState>();
  if (!await ensureVaultPassword(context)) return;
  await state.hideVideo(v);
  if (context.mounted) snack(context, state.s.itemHidden);
}

Future<void> hideFolderAction(BuildContext context, String folder) async {
  final state = context.read<AppState>();
  if (!await ensureVaultPassword(context)) return;
  await state.hideFolder(folder);
  if (context.mounted) snack(context, state.s.folderHidden);
}

Future<void> renameVideoAction(BuildContext context, VideoItem v) async {
  final state = context.read<AppState>();
  final s = state.s;
  final ctrl = TextEditingController(text: v.name);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.rename),
      content: TextField(controller: ctrl, autofocus: true,
          decoration: InputDecoration(hintText: s.newName)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.save)),
      ],
    ),
  );
  if (ok != true || ctrl.text.trim().isEmpty || !context.mounted) return;
  var done = false;
  try { done = await state.media.renameVideo(v.uri, ctrl.text.trim()); }
  catch (_) {}
  await state.refreshLibrary(requestIfNeeded: false);
  if (context.mounted) snack(context, done ? s.renamed : s.renameFailed);
}

/// Context menu for a video (favorite, playlist, hide, details, rename, delete).
Future<void> videoMenu(BuildContext context, VideoItem v,
    {required VoidCallback onPlay, Playlist? fromPlaylist,
    bool inVault = false}) async {
  final state = context.read<AppState>();
  final s = state.s;
  final fav = state.isFavorite(v);
  await showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.play_arrow_rounded),
          title: Text(s.play),
          onTap: () { Navigator.pop(ctx); onPlay(); },
        ),
        ListTile(
          leading: Icon(fav ? Icons.favorite : Icons.favorite_border,
              color: fav ? Colors.pinkAccent : null),
          title: Text(fav ? s.removeFavorite : s.addFavorite),
          onTap: () async {
            await state.toggleFavorite(v);
            if (ctx.mounted) Navigator.pop(ctx);
          },
        ),
        ListTile(
          leading: const Icon(Icons.playlist_add),
          title: Text(s.addToPlaylist),
          onTap: () { Navigator.pop(ctx); addToPlaylistDialog(context, [v]); },
        ),
        if (fromPlaylist != null)
          ListTile(
            leading: const Icon(Icons.playlist_remove),
            title: Text(s.removeFromPlaylist),
            onTap: () async {
              await state.removeFromPlaylist(fromPlaylist, v);
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
        if (inVault)
          ListTile(
            leading: const Icon(Icons.visibility_outlined),
            title: Text(s.unhide),
            onTap: () async {
              Navigator.pop(ctx);
              await state.unhideVideo(v);
              if (context.mounted) snack(context, s.itemUnhidden);
            },
          )
        else if (!v.isStream && v.id >= 0)
          ListTile(
            leading: const Icon(Icons.visibility_off_outlined),
            title: Text(s.hide),
            onTap: () { Navigator.pop(ctx); hideVideoAction(context, v); },
          ),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(s.details),
          onTap: () {
            Navigator.pop(ctx);
            showVideoDetails(context, v, onPlay: onPlay,
                hideLabel: inVault ? s.unhide : s.hide,
                onHide: v.id < 0 ? null : () async {
                  if (inVault) {
                    await state.unhideVideo(v);
                    if (context.mounted) snack(context, s.itemUnhidden);
                  } else {
                    await hideVideoAction(context, v);
                  }
                },
                onDelete: (!v.isStream && v.id >= 0)
                    ? () => deleteVideosAction(context, [v])
                    : null);
          },
        ),
        if (!v.isStream && v.id >= 0) ...[
          ListTile(
            leading: const Icon(Icons.drive_file_rename_outline),
            title: Text(s.rename),
            onTap: () { Navigator.pop(ctx); renameVideoAction(context, v); },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
            title: Text(s.delete,
                style: const TextStyle(color: Colors.redAccent)),
            onTap: () { Navigator.pop(ctx); deleteVideosAction(context, [v]); },
          ),
        ],
        const SizedBox(height: 8),
      ]),
    ),
  );
}
