import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/app_localizations.dart';
import '../core/theme/app_colors.dart';
import '../features/live_display/presentation/live_display_screen.dart';
import '../features/splash/presentation/animated_splash_screen.dart';
import 'providers.dart';

class IpayApp extends ConsumerStatefulWidget {
  const IpayApp({super.key});

  @override
  ConsumerState<IpayApp> createState() => _IpayAppState();
}

class _IpayAppState extends ConsumerState<IpayApp> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryBlue,
      brightness: Brightness.light,
      surface: AppColors.page,
    );

    return MaterialApp(
      title: 'iPay Live',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      onGenerateTitle: (context) => context.l10n.appTitle,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme.copyWith(
          primary: AppColors.primaryBlue,
          secondary: AppColors.secondaryRed,
          tertiary: AppColors.tertiaryGold,
          surface: AppColors.page,
          onSurface: AppColors.ink,
        ),
        scaffoldBackgroundColor: AppColors.page,
        fontFamily: 'Atkinson Hyperlegible',
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            color: AppColors.ink,
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1.08,
          ),
          titleLarge: TextStyle(
            color: AppColors.ink,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: TextStyle(
            color: AppColors.ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: TextStyle(
            color: AppColors.ink,
            fontSize: 17,
            height: 1.35,
          ),
          bodyMedium: TextStyle(
            color: AppColors.mutedInk,
            fontSize: 15,
            height: 1.35,
          ),
          labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.page,
          foregroundColor: AppColors.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 54),
            padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primaryBlue,
            minimumSize: const Size(0, 48),
            side: const BorderSide(color: AppColors.divider),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: _showSplash
            ? AnimatedSplashScreen(
                key: const ValueKey('ipay-splash'),
                onFinished: () {
                  if (mounted) setState(() => _showSplash = false);
                },
              )
            : const LiveDisplayScreen(key: ValueKey('live-display')),
      ),
    );
  }
}
