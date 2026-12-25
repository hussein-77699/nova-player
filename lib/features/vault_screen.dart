import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../shared/actions.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';
import 'library_screen.dart';

Future<void> openVault(BuildContext context) {
  return Navigator.push(context,
      MaterialPageRoute(builder: (_) => const VaultScreen()));
}

/// Protected "Hidden" section. Authentication (biometrics or the app
/// password) is required every time it is opened, and it re-locks if the
/// app is backgrounded while it is the visible screen.
class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});
  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen>
    with WidgetsBindingObserver {
  bool _unlocked = false;
  bool _authenticating = false;
  String _biometricStatus = 'unavailable';
  String? _error;
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initAuth());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused && _unlocked && !_authenticating) {
      final route = ModalRoute.of(context);
      if (route != null && route.isCurrent) {
        setState(() => _unlocked = false);
      }
    }
  }

  Future<void> _initAuth() async {
    final state = context.read<AppState>();
    if (!state.hasVaultPassword) {
      // First time: guide password setup before anything is shown.
      final ok = await setVaultPasswordDialog(context, firstTime: true);
      if (!mounted) return;
      if (ok) {
        setState(() => _unlocked = true);
      } else {
        Navigator.pop(context);
      }
      return;
    }
    try {
      _biometricStatus = await state.media.biometricStatus();
    } catch (_) {
      _biometricStatus = 'unavailable';
    }
    if (!mounted) return;
    setState(() {});
    if (_biometricStatus == 'available') {
      await _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final state = context.read<AppState>();
    final s = state.s;
    _authenticating = true;
    String result;
    try {
      result = await state.media.authenticateBiometric(
        title: s.biometricTitle,
        subtitle: s.biometricSubtitle,
        cancelLabel: s.usePassword,
      );
    } catch (_) {
      result = 'error';
    }
    _authenticating = false;
    if (!mounted) return;
    if (result == 'success') {
      setState(() { _unlocked = true; _error = null; });
    }
    // Cancelled/error: stay on the password form.
  }

  void _tryPassword() {
    final state = context.read<AppState>();
    if (state.verifyVaultPassword(_passCtrl.text)) {
      _passCtrl.clear();
      setState(() { _unlocked = true; _error = null; });
    } else {
      setState(() => _error = state.s.wrongPassword);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    if (!_unlocked) {
      return Scaffold(
        appBar: AppBar(title: Text(s.hidden)),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.14),
                ),
                child: Icon(Icons.lock_rounded, size: 54,
                    color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(height: 24),
              Text(s.hidden,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Text(s.hiddenSub, textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).hintColor,
                      height: 1.5)),
              const SizedBox(height: 28),
              TextField(
                controller: _passCtrl, obscureText: true,
                decoration: InputDecoration(
                  labelText: s.enterPassword,
                  prefixIcon: const Icon(Icons.lock_outline),
                  errorText: _error,
                ),
                onSubmitted: (_) => _tryPassword(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _tryPassword,
                  icon: const Icon(Icons.lock_open_rounded),
                  label: Text(s.unlockVault),
                ),
              ),
              const SizedBox(height: 12),
              if (_biometricStatus == 'available')
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _tryBiometric,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(s.unlockWithBiometric),
                  ),
                )
              else
                Text(s.biometricUnavailable, textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Theme.of(context).hintColor, fontSize: 12.5)),
            ]),
          ),
        ),
      );
    }

    final hiddenFolders = state.hiddenFolders.toList()..sort();
    final hiddenVideos = state.hiddenVideos;
    return Scaffold(
      appBar: AppBar(title: Text(s.hidden), actions: [
        IconButton(
          tooltip: s.changePassword,
          icon: const Icon(Icons.password_outlined),
          onPressed: () => setVaultPasswordDialog(context),
        ),
      ]),
      body: Column(children: [
        if (hiddenFolders.isNotEmpty) ...[
          SectionHeader(title: s.hiddenFolders),
          for (final folder in hiddenFolders)
            ListTile(
              leading: const Icon(Icons.folder_rounded),
              title: Text(folder),
              subtitle: Text(s.videosCount(state.videos
                  .where((v) => v.folder == folder).length)),
              trailing: TextButton.icon(
                onPressed: () async {
                  await state.unhideFolder(folder);
                  if (context.mounted) snack(context, s.folderUnhidden);
                },
                icon: const Icon(Icons.visibility_outlined),
                label: Text(s.unhide),
              ),
            ),
          SectionHeader(title: s.hiddenVideos),
        ],
        Expanded(
          child: hiddenVideos.isEmpty && hiddenFolders.isNotEmpty
              ? EmptyState(icon: Icons.visibility_off_outlined,
                  title: s.hiddenVideos, subtitle: s.noHiddenSub)
              : VideoCollectionView(
                  items: hiddenVideos,
                  emptyTitle: s.noHidden,
                  emptySubtitle: s.noHiddenSub,
                  inVault: true,
                ),
        ),
      ]),
    );
  }
}
