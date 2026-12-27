import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config/app_constants.dart';
import 'core/logging/app_logger.dart';
import 'core/performance/memory_tuning.dart';
import 'data/auth/auth_state.dart';
import 'presentation/providers/core_providers.dart';
import 'presentation/screens/app_shell.dart';
import 'presentation/screens/login_screen.dart';
import 'presentation/theme/melodrome_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MemoryTuning.configureImageCache();
  await AppLogger.init();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.error(
      'FlutterError: ${details.exceptionAsString()}',
      null,
      details.stack,
    );
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error('PlatformError no controlado', error, stack);
    return false;
  };

  runApp(const ProviderScope(child: MelodromeApp()));
}

class MelodromeApp extends ConsumerWidget {
  const MelodromeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authStatus = ref.watch(
      authControllerProvider.select((s) => s.status),
    );

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: MelodromeTheme.buildDarkTheme(),
      home: switch (authStatus) {
        AuthStatus.initializing => const _SplashBootScreen(),
        AuthStatus.authenticated => const AppShell(),
        AuthStatus.unauthenticated ||
        AuthStatus.authenticating =>
          const LoginScreen(),
      },
    );
  }
}

class _SplashBootScreen extends StatelessWidget {
  const _SplashBootScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: MelodromeColors.shellBackground,
      body: Center(
        child: SizedBox(
          width: 32,
          height: 32,
          child: CircularProgressIndicator(
            strokeWidth: 2.6,
            color: MelodromeColors.accent,
          ),
        ),
      ),
    );
  }
}
