import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../models/models.dart';
import '../shared/actions.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';
import 'notifications_screen.dart';
import 'vault_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int? _cacheSize;
  Map<String, int>? _storage;

  @override
  void initState() {
    super.initState();
    _loadStorage();
  }

  Future<void> _loadStorage() async {
    final media = context.read<AppState>().media;
    try {
      final c = await media.cacheSize();
      final st = await media.storageInfo();
      if (mounted) setState(() { _cacheSize = c; _storage = st; });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final st = state.settings;
    final tabLabels = [s.home, s.videos, s.folders, s.playlists, s.settings];

    Widget header(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 6),
          child: Text(t, style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w900, fontSize: 15)),
        );

    return ListView(children: [
      header(s.general),
      ListTile(
        leading: const Icon(Icons.language),
        title: Text(s.language),
        trailing: SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'ar', label: Text(s.arabic)),
            ButtonSegment(value: 'en', label: Text(s.english)),
          ],
          selected: {st.language},
          onSelectionChanged: (v) { st.language = v.first; state.saveSettings(); },
        ),
      ),
      ListTile(
        leading: const Icon(Icons.brightness_6_outlined),
        title: Text(s.theme),
        trailing: SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'dark', icon: const Icon(Icons.dark_mode, size: 18)),
            ButtonSegment(value: 'light', icon: const Icon(Icons.light_mode, size: 18)),
            ButtonSegment(value: 'system', icon: const Icon(Icons.phone_android, size: 18)),
          ],
          selected: {st.themeMode},
          onSelectionChanged: (v) { st.themeMode = v.first; state.saveSettings(); },
        ),
        subtitle: Text(st.themeMode == 'dark' ? s.dark
            : st.themeMode == 'light' ? s.light : s.system),
      ),
      ListTile(
        leading: const Icon(Icons.palette_outlined),
        title: Text(s.accent),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 10, children: [
            for (var i = 0; i < accentColors.length; i++)
              GestureDetector(
                onTap: () { st.accentIndex = i; state.saveSettings(); },
                child: Container(width: 38, height: 38,
                  decoration: BoxDecoration(
                    color: accentColors[i], shape: BoxShape.circle,
                    border: Border.all(
                        color: st.accentIndex == i
                            ? Theme.of(context).colorScheme.onSurface
                            : Colors.transparent, width: 3),
                  ),
                  child: st.accentIndex == i
                      ? const Icon(Icons.check, color: Colors.white, size: 20)
                      : null,
                ),
              ),
          ]),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.home_outlined),
        title: Text(s.startupTab),
        trailing: DropdownButton<int>(
          value: st.startupTab,
          underline: const SizedBox.shrink(),
          items: [for (var i = 0; i < 5; i++)
            DropdownMenuItem(value: i, child: Text(tabLabels[i]))],
          onChanged: (v) { if (v != null) { st.startupTab = v; state.saveSettings(); } },
        ),
      ),
      header(s.playback),
      ListTile(
        leading: const Icon(Icons.speed),
        title: Text(s.defaultSpeed),
        trailing: DropdownButton<double>(
          value: st.defaultSpeed,
          underline: const SizedBox.shrink(),
          items: [for (final v in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
            DropdownMenuItem(value: v, child: Text('${v}x'))],
          onChanged: (v) { if (v != null) { st.defaultSpeed = v; state.saveSettings(); } },
        ),
      ),
      SwitchListTile(
        secondary: const Icon(Icons.restore),
        title: Text(s.autoResume), subtitle: Text(s.autoResumeSub),
        value: st.autoResume,
        onChanged: (v) { st.autoResume = v; state.saveSettings(); },
      ),
      SwitchListTile(
        secondary: const Icon(Icons.screen_rotation_outlined),
        title: Text(s.autoRotate), subtitle: Text(s.autoRotateSub),
        value: st.autoRotate,
        onChanged: (v) { st.autoRotate = v; state.saveSettings(); },
      ),
      SwitchListTile(
        secondary: const Icon(Icons.touch_app_outlined),
        title: Text(s.gestures), subtitle: Text(s.gesturesSub),
        value: st.gestures,
        onChanged: (v) { st.gestures = v; state.saveSettings(); },
      ),
      ListTile(
        leading: const Icon(Icons.touch_app_outlined),
        title: Text(s.holdSpeedInfo),
        subtitle: Text(s.holdSpeedInfoSub),
      ),
      ListTile(
        leading: const Icon(Icons.fast_forward_outlined),
        title: Text(s.doubleTapSeconds),
        trailing: DropdownButton<int>(
          value: st.doubleTapSeconds,
          underline: const SizedBox.shrink(),
          items: [for (final v in [5, 10, 15, 30])
            DropdownMenuItem(value: v, child: Text('${v}s'))],
          onChanged: (v) { if (v != null) { st.doubleTapSeconds = v; state.saveSettings(); } },
        ),
      ),
      header(s.subtitles),
      ListTile(
        leading: const Icon(Icons.format_size),
        title: Text('${s.subtitleSize}: ${st.subtitleSize.round()}'),
        subtitle: Slider(value: st.subtitleSize, min: 12, max: 34,
            onChanged: (v) { st.subtitleSize = v; state.saveSettings(); }),
      ),
      ListTile(
        leading: const Icon(Icons.color_lens_outlined),
        title: Text(s.subtitleColor),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 10, children: [
            for (final col in [0xFFFFFFFF, 0xFFFFFF00, 0xFF00E5FF,
                0xFF69F0AE, 0xFFFF80AB, 0xFFFFAB40])
              GestureDetector(
                onTap: () { st.subtitleColor = col; state.saveSettings(); },
                child: Container(width: 36, height: 36,
                  decoration: BoxDecoration(color: Color(col),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: st.subtitleColor == col
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey, width: 3))),
              ),
          ]),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.opacity_outlined),
        title: Text('${s.subtitleBg}: ${(st.subtitleBgOpacity * 100).round()}%'),
        subtitle: Slider(value: st.subtitleBgOpacity, min: 0, max: 0.95,
            onChanged: (v) { st.subtitleBgOpacity = v; state.saveSettings(); }),
      ),
      ListTile(
        leading: const Icon(Icons.vertical_align_bottom),
        title: Text('${s.subtitlePos}: ${(st.subtitlePosition * 100).round()}%'),
        subtitle: Slider(value: st.subtitlePosition, min: 0.02, max: 0.45,
            onChanged: (v) { st.subtitlePosition = v; state.saveSettings(); }),
      ),
      ListTile(
        leading: const Icon(Icons.sync_outlined),
        title: Text('${s.subtitleSync}: ${st.subtitleOffsetMs} ms'),
        subtitle: Slider(value: st.subtitleOffsetMs.toDouble(),
            min: -10000, max: 10000, divisions: 80,
            onChanged: (v) { st.subtitleOffsetMs = v.round(); state.saveSettings(); }),
      ),
      header(s.notifications),
      ListTile(
        leading: const Icon(Icons.notifications_active_outlined),
        title: Text(s.notifications),
        subtitle: Text(s.notificationsSub),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen())),
      ),
      header(s.privacySection),
      ListTile(
        leading: const Icon(Icons.visibility_off_outlined),
        title: Text(s.hidden),
        subtitle: Text(s.hiddenSub),
        trailing: const Icon(Icons.lock_outline),
        onTap: () => openVault(context),
      ),
      ListTile(
        leading: const Icon(Icons.password_outlined),
        title: Text(state.hasVaultPassword ? s.changePassword : s.setPassword),
        subtitle: Text(s.vaultSetupTitle),
        onTap: () => setVaultPasswordDialog(context,
            firstTime: !state.hasVaultPassword),
      ),
      header(s.library),
      ListTile(
        leading: const Icon(Icons.sort),
        title: Text(s.defaultSort),
        trailing: DropdownButton<String>(
          value: st.sortField,
          underline: const SizedBox.shrink(),
          items: [
            DropdownMenuItem(value: SortField.name.name, child: Text(s.sortName)),
            DropdownMenuItem(value: SortField.date.name, child: Text(s.sortDate)),
            DropdownMenuItem(value: SortField.duration.name, child: Text(s.sortDuration)),
            DropdownMenuItem(value: SortField.size.name, child: Text(s.sortSize)),
          ],
          onChanged: (v) { if (v != null) { st.sortField = v; state.saveSettings(); } },
        ),
      ),
      SwitchListTile(
        secondary: const Icon(Icons.arrow_upward),
        title: Text(s.ascending),
        value: st.sortAsc,
        onChanged: (v) { st.sortAsc = v; state.saveSettings(); },
      ),
      ListTile(
        leading: const Icon(Icons.grid_view_outlined),
        title: Text(s.defaultLayout),
        trailing: SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(s.grid)),
            ButtonSegment(value: false, label: Text(s.list)),
          ],
          selected: {st.gridLayout},
          onSelectionChanged: (v) { st.gridLayout = v.first; state.saveSettings(); },
        ),
      ),
      SwitchListTile(
        secondary: const Icon(Icons.image_outlined),
        title: Text(s.thumbnails), subtitle: Text(s.thumbnailsSub),
        value: st.thumbnails,
        onChanged: (v) { st.thumbnails = v; state.saveSettings(); },
      ),
      ListTile(
        leading: const Icon(Icons.folder_off_outlined),
        title: Text(s.excludedFolders),
        subtitle: Text(
            st.excludedFolders
                    .where((f) => !state.hiddenFolders.contains(f))
                    .isEmpty
                ? s.noneExcluded
                : st.excludedFolders
                    .where((f) => !state.hiddenFolders.contains(f))
                    .join('، ')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _excludedFoldersSheet(context),
      ),
      ListTile(
        leading: const Icon(Icons.refresh),
        title: Text(s.rescan),
        onTap: () async {
          await state.refreshLibrary();
          if (context.mounted) snack(context, s.done);
        },
      ),
      header(s.storage),
      ListTile(
        leading: const Icon(Icons.cached_outlined),
        title: Text(s.cacheSize),
        subtitle: Text(_cacheSize == null ? s.loading : fmtSize(_cacheSize!)),
        trailing: TextButton(
          onPressed: () async {
            await state.media.clearCache();
            await _loadStorage();
            if (context.mounted) snack(context, s.cacheCleared);
          },
          child: Text(s.clearCache),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.storage_outlined),
        title: Text(s.deviceStorage),
        subtitle: Text(_storage == null
            ? s.loading
            : '${fmtSize(_storage!['available']!)} ${s.freeOf} ${fmtSize(_storage!['total']!)}'),
      ),
      ListTile(
        leading: const Icon(Icons.video_library_outlined),
        title: Text(s.librarySummary),
        subtitle: Text('${s.videosCount(state.visibleVideos.length)} • ${fmtSize(state.totalSize)}'),
      ),
      header(s.about),
      ListTile(
        leading: const NovaLogo(size: 40),
        title: const Text('NOVA PLAYER',
            style: TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text('${s.version} 1.2.0'),
      ),
      ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: Text(s.privacy),
        onTap: () => showDialog(context: context, builder: (ctx) => AlertDialog(
          title: Text(s.privacy),
          content: Text(s.privacyBody),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx),
              child: Text(s.done))],
        )),
      ),
      ListTile(
        leading: const Icon(Icons.description_outlined),
        title: Text(s.licenses),
        onTap: () => showLicensePage(context: context,
            applicationName: 'NOVA PLAYER', applicationVersion: '1.2.0'),
      ),
      ListTile(
        leading: const Icon(Icons.feedback_outlined),
        title: Text(s.feedback),
        subtitle: const Text('feedback@novaplayer.app'),
        onTap: () async {
          await Clipboard.setData(
              const ClipboardData(text: 'feedback@novaplayer.app'));
          if (context.mounted) snack(context, s.feedbackCopied);
        },
      ),
      const SizedBox(height: 30),
    ]);
  }

  void _excludedFoldersSheet(BuildContext context) {
    final state = context.read<AppState>();
    final s = state.s;
    // Hidden folder names must not leak here.
    final allFolders = state.videos.map((v) => v.folder)
        .where((f) => f.isNotEmpty && !state.hiddenFolders.contains(f))
        .toSet().toList()..sort();
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(s.excludedFolders,
              style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(s.excludedFoldersSub)),
          if (allFolders.isEmpty)
            Padding(padding: const EdgeInsets.all(24), child: Text(s.noVideos)),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final f in allFolders)
                CheckboxListTile(
                  title: Text(f),
                  value: state.settings.excludedFolders.contains(f),
                  onChanged: (v) {
                    setLocal(() {
                      if (v == true) {
                        state.settings.excludedFolders.add(f);
                      } else {
                        state.settings.excludedFolders.remove(f);
                      }
                    });
                    state.saveSettings();
                  },
                ),
            ]),
          ),
          const SizedBox(height: 12),
        ]),
      )),
    );
  }
}
