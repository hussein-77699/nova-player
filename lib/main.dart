import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';
import 'features/player_screen.dart' show allOrientations;
import 'features/shell.dart';
import 'state/app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(allOrientations);
  runApp(ChangeNotifierProvider(
    create: (_) => AppState()..init(),
    child: const NovaApp(),
  ));
}

class NovaApp extends StatefulWidget {
  const NovaApp({super.key});
  @override
  State<NovaApp> createState() => _NovaAppState();
}

class _NovaAppState extends State<NovaApp> {
  bool _splashMinElapsed = false;

  @override
  void initState() {
    super.initState();
    // Keep the branded splash visible briefly instead of flashing past it.
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _splashMinElapsed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final st = state.settings;
    final accent = accentColors[st.accentIndex % accentColors.length];
    final showSplash = !_splashMinElapsed ||
        !state.loaded ||
        (state.status == LibraryStatus.loading && state.videos.isEmpty &&
            st.onboarded);
    final Widget home = showSplash
        ? const SplashScreen(key: ValueKey('splash'))
        : !st.onboarded
            ? const OnboardingScreen(key: ValueKey('onboarding'))
            : state.status == LibraryStatus.denied
                ? const PermissionScreen(key: ValueKey('permission'))
                : const MainShell(key: ValueKey('shell'));
    return MaterialApp(
      title: 'NOVA PLAYER',
      debugShowCheckedModeBanner: false,
      theme: novaTheme(dark: false, accent: accent),
      darkTheme: novaTheme(dark: true, accent: accent),
      themeMode: switch (st.themeMode) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      },
      builder: (context, child) => Directionality(
        textDirection: state.isAr ? TextDirection.rtl : TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: home,
      ),
    );
  }
}
