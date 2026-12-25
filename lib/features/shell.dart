import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../shared/actions.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'player_screen.dart';
import 'playlists_screen.dart';
import 'settings_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() { _anim.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().s;
    final fade = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1B0B3B), Color(0xFF07031A), Color(0xFF03182B)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: fade,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ScaleTransition(
                scale: Tween(begin: 0.72, end: 1.0).animate(
                    CurvedAnimation(parent: _anim, curve: Curves.easeOutBack)),
                child: const NovaLogo(size: 128),
              ),
              const SizedBox(height: 30),
              SlideTransition(
                position: Tween(
                        begin: const Offset(0, 0.35), end: Offset.zero)
                    .animate(fade),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        Color(0xFF00E5FF), Color(0xFFB388FF), Color(0xFFFF5CA8)
                      ],
                    ).createShader(bounds),
                    child: const Text('NOVA PLAYER',
                        style: TextStyle(
                            color: Colors.white, fontSize: 34,
                            fontWeight: FontWeight.w900, letterSpacing: 3)),
                  ),
                  const SizedBox(height: 10),
                  Text(s.tagline,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 15)),
                ]),
              ),
              const SizedBox(height: 44),
              SizedBox(
                width: 150,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: const LinearProgressIndicator(
                    minHeight: 4,
                    color: Color(0xFF00D1FF),
                    backgroundColor: Colors.white12,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final pages = [
      (Icons.video_library_rounded, s.onboard1T, s.onboard1B),
      (Icons.touch_app_rounded, s.onboard2T, s.onboard2B),
      (Icons.shield_rounded, s.onboard3T, s.onboard3B),
    ];
    Future<void> finish() async {
      state.settings.onboarded = true;
      await state.saveSettings();
      await state.refreshLibrary();
    }
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(onPressed: finish, child: Text(s.skip)),
          ),
          Expanded(
            child: PageView.builder(
              controller: _page,
              itemCount: pages.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (ctx, i) {
                final (icon, title, body) = pages[i];
                return Padding(
                  padding: const EdgeInsets.all(36),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                    if (i == 0) const NovaLogo(size: 104)
                    else Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Theme.of(ctx).colorScheme.primary
                            .withValues(alpha: 0.14),
                      ),
                      child: Icon(icon, size: 64,
                          color: Theme.of(ctx).colorScheme.primary),
                    ),
                    const SizedBox(height: 32),
                    Text(title, textAlign: TextAlign.center,
                        style: Theme.of(ctx).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 14),
                    Text(body, textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(ctx).hintColor,
                            fontSize: 16, height: 1.5)),
                  ]),
                );
              },
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < pages.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: _index == i ? 26 : 9, height: 9,
                decoration: BoxDecoration(
                  color: _index == i
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
          ]),
          const SizedBox(height: 26),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 30),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (_index < pages.length - 1) {
                    _page.nextPage(duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOut);
                  } else {
                    finish();
                  }
                },
                child: Text(_index < pages.length - 1 ? s.next : s.getStarted),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class PermissionScreen extends StatelessWidget {
  const PermissionScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final denied = state.status == LibraryStatus.denied;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const NovaLogo(size: 96),
            const SizedBox(height: 28),
            Text(denied ? s.permissionDenied : s.permissionTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            Text(denied ? s.permissionDeniedSub : s.permissionBody,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).hintColor,
                    fontSize: 16, height: 1.5)),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => state.refreshLibrary(),
                icon: const Icon(Icons.video_library_outlined),
                label: Text(s.grantPermission),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => state.media.openAppSettings(),
                child: Text(s.openSystemSettings),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => openFileAction(context),
              icon: const Icon(Icons.file_open_outlined),
              label: Text(s.openFile),
            ),
            TextButton.icon(
              onPressed: () => streamDialog(context),
              icon: const Icon(Icons.cast_outlined),
              label: Text(s.streamUrl),
            ),
          ]),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int? _tab;
  bool _checkedIntent = false;

  @override
  void initState() {
    super.initState();
    // The main app always rotates freely; only the player may constrain
    // orientation, and it restores this on exit.
    SystemChrome.setPreferredOrientations(allOrientations);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      // Catch videos added while away, and honor notification taps that
      // arrived while the app was already running.
      _handlePendingNotification();
      _checkNewVideosOnResume();
    }
  }

  Future<void> _checkNewVideosOnResume() async {
    final state = context.read<AppState>();
    try {
      final r = await state.media.checkNewVideos();
      final n = (r['newCount'] as num?)?.toInt() ?? 0;
      if (n > 0 && mounted) {
        await state.refreshLibrary(requestIfNeeded: false);
      }
    } catch (_) {}
  }

  Future<void> _handlePendingNotification() async {
    final state = context.read<AppState>();
    try {
      final action = await state.media.pendingNotificationAction();
      if (action == null || !mounted) return;
      if (action['action'] == 'recent') {
        // Show the Videos tab sorted by most recently added.
        state.settings.sortField = 'date';
        state.settings.sortAsc = false;
        await state.saveSettings();
        if (mounted) setState(() => _tab = 1);
        return;
      }
      if (action['action'] == 'video') {
        final id = (action['id'] as num?)?.toInt() ?? -1;
        var queue = state.recentlyAdded;
        var index = queue.indexWhere((v) => v.id == id);
        if (index < 0) {
          await state.refreshLibrary(requestIfNeeded: false);
          queue = state.recentlyAdded;
          index = queue.indexWhere((v) => v.id == id);
        }
        if (!mounted) return;
        if (index < 0) {
          snack(context, state.s.notifVideoGone);
          return;
        }
        await openPlayer(context, queue, index);
      }
    } catch (_) {}
  }

  /// One-time gentle prompt to enable new-video alerts (never repeated).
  Future<void> _maybePromptNotifications() async {
    final state = context.read<AppState>();
    final st = state.settings;
    if (st.notifPrompted || !st.onboarded) return;
    st.notifPrompted = true;
    await state.saveSettings();
    try {
      final status = await state.media.notifStatus();
      if (status['permissionGranted'] == true || !mounted) return;
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final s = state.s;
    final enable = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined, size: 40),
        title: Text(s.notifPromptTitle),
        content: Text(s.notifPromptBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.notifPromptLater)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.notifPromptYes)),
        ],
      ),
    );
    if (enable == true) {
      st.notifEnabled = true;
      st.notifNewVideos = true;
      await state.saveSettings();
      await state.media.requestNotifPermission();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tab ??= context.read<AppState>().settings.startupTab.clamp(0, 4);
    if (!_checkedIntent) {
      _checkedIntent = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final state = context.read<AppState>();
        await _handlePendingNotification();
        await _maybePromptNotifications();
        try {
          final uri = await state.media.pendingIntentUri();
          if (uri != null && uri.isNotEmpty && mounted) {
            final name = Uri.parse(uri).pathSegments.isNotEmpty
                ? Uri.decodeComponent(Uri.parse(uri).pathSegments.last)
                : 'video';
            await openPlayer(context,
                [VideoItem(id: -1, name: name, uri: uri)], 0);
          }
        } catch (_) {}
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final tab = _tab ?? 0;
    final titles = [s.appName, s.videos, s.folders, s.playlists, s.settings];
    final pages = [
      HomeScreen(goTab: (t) => setState(() => _tab = t)),
      const VideosScreen(),
      const FoldersScreen(),
      const PlaylistsScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          if (tab == 0) ...[const NovaLogo(size: 34), const SizedBox(width: 10)],
          Text(titles[tab],
              style: const TextStyle(fontWeight: FontWeight.w900)),
        ]),
        actions: [
          if (tab != 4)
            IconButton(tooltip: s.search, icon: const Icon(Icons.search),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SearchScreen()))),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'open') openFileAction(context);
              if (v == 'stream') streamDialog(context);
              if (v == 'rescan') state.refreshLibrary();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'open', child: Text(s.openFile)),
              PopupMenuItem(value: 'stream', child: Text(s.streamUrl)),
              PopupMenuItem(value: 'rescan', child: Text(s.rescan)),
            ],
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded), label: s.home),
          NavigationDestination(
              icon: const Icon(Icons.video_library_outlined),
              selectedIcon: const Icon(Icons.video_library_rounded),
              label: s.videos),
          NavigationDestination(
              icon: const Icon(Icons.folder_outlined),
              selectedIcon: const Icon(Icons.folder_rounded), label: s.folders),
          NavigationDestination(
              icon: const Icon(Icons.playlist_play_outlined),
              selectedIcon: const Icon(Icons.playlist_play_rounded),
              label: s.playlists),
          NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: s.settings),
        ],
      ),
    );
  }
}
