import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/crash_reporting.dart';
import 'core/formatters.dart';
import 'data/localities.dart';
import 'design/design.dart';
import 'l10n/app_localizations.dart';
import 'navigation/app_router.dart';
import 'providers/app_state_provider.dart';
import 'providers/auth_controller.dart';
import 'widgets/demo_banner.dart';

/// Supabase settings, injected at build time:
///   flutter run --dart-define-from-file=env/dev.json
/// env/dev.json is gitignored; env/example.json shows the expected keys.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // First, so that a failure in the steps below is reported.
  await CrashReporting.init();
  registerFontLicense();
  registerPlacesLicense();
  // Edge to edge (enforced from Android 15): the app draws behind the
  // status and gesture bars, whose icons follow AppSystemBars.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(AppSystemBars.onCanvas);

  if (_supabaseUrl.isEmpty || _supabasePublishableKey.isEmpty) {
    runApp(const _MissingConfigApp());
    return;
  }

  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabasePublishableKey,
  );
  await initFormats();
  await Localities.load();
  final prefs = await SharedPreferences.getInstance();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppStateProvider(prefs: prefs)),
      ],
      child: const SureSeatApp(),
    ),
  );
}

/// Lists the bundled font's licence (SIL OFL 1.1, a condition of bundling
/// it) on the app's licences page, next to the packages' licences.
void registerFontLicense() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['IBM Plex Sans Arabic'], // l10n-ignore: font name
      await rootBundle.loadString('assets/fonts/OFL.txt'), // l10n-ignore: path
    );
  });
}

/// Credits GeoNames (CC BY 4.0, a condition of using its data) for the
/// towns in assets/data/tn_localities.json, on the app's licences page.
void registerPlacesLicense() {
  LicenseRegistry.addLicense(() async* {
    // l10n-ignore-start: licence text, shown as published
    yield const LicenseEntryWithLineBreaks(
      ['GeoNames'],
      'Tunisian towns and governorates: GeoNames (https://www.geonames.org/), '
      'licensed under Creative Commons Attribution 4.0 '
      '(https://creativecommons.org/licenses/by/4.0/). '
      'Names curated and translated for SureSeat; '
      'built by tool/build_localities.py.',
    );
    // l10n-ignore-end
  });
}

class SureSeatApp extends StatefulWidget {
  /// [authController] is for tests; the app creates one on Supabase.
  const SureSeatApp({super.key, this.authController});

  final AuthController? authController;

  @override
  State<SureSeatApp> createState() => _SureSeatAppState();
}

class _SureSeatAppState extends State<SureSeatApp> {
  late final AuthController _auth =
      widget.authController ?? AuthController.supabase();

  /// Follows [_auth]: a session that ends, whatever the screen (a dialog,
  /// a chat, a form), clears every tab and shows Login.
  late final GoRouter _router = buildAppRouter(auth: _auth);

  @override
  void dispose() {
    _router.dispose();
    if (widget.authController == null) _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AuthController>.value(
      value: _auth,
      child: Consumer<AppStateProvider>(
        builder: (context, appState, child) {
          return MaterialApp.router(
            onGenerateTitle: (context) => AppLocalizations.of(context).appName,
            routerConfig: _router,
            // Above the navigator: every screen of a demo session keeps it.
            builder: (context, child) =>
                DemoBanner(child: child ?? const SizedBox.shrink()),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            // Null until the user picks a language: the device's, or French.
            locale: appState.locale,
            localeListResolutionCallback: (locales, _) =>
                resolveDeviceLocale(locales),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: appLocales,
          );
        },
      ),
    );
  }
}

/// Shown instead of the app when it was built without the Supabase settings.
/// For developers only, so not translated.
// l10n-ignore-start: developer-only screen
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Missing Supabase configuration.\n\n'
              'Build or run with:\n'
              '--dart-define-from-file=env/dev.json\n\n'
              '(copy env/example.json to env/dev.json and fill it in)',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

// l10n-ignore-end
