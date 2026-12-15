import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'commons/widgets/splash/splash_screen.dart';
import 'bindings/general_bindings.dart';
import 'data/services/maps/google_maps_config_service.dart';
import 'routes/app_routes.dart';
import 'routes/routes.dart';
import 'utils/constants/text_strings.dart';
import 'utils/theme/theme.dart';
import 'utils/url_strategy/url_strategy.dart';
import 'firebase_options.dart';

void main() async {
  /// -- Configure URL strategy (removes '#' in Web URLs)
  configureUrlStrategy();

  /// -- Widgets Binding
  final WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

  /// -- Enable Web Semantics so search crawlers & screen readers can read rendered page content
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  }

  /// -- GetX Local Storage
  await GetStorage.init();

  /// -- Await Native Splash
  AvailSplashHelper.preserveSplash(widgetsBinding: widgetsBinding);

  /// -- Initialize Firebase
  bool isFirebaseReady = Firebase.apps.isNotEmpty;
  if (!isFirebaseReady) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      isFirebaseReady = Firebase.apps.isNotEmpty;
      debugPrint("Firebase Initialized Successfully");
    } on FirebaseException catch (e) {
      if (e.code == 'duplicate-app') {
        isFirebaseReady = Firebase.apps.isNotEmpty;
      } else {
        debugPrint("Firebase Initialization Error: $e");
      }
    } catch (e) {
      debugPrint("Firebase Initialization Error: $e");
    }
  }

  /// -- Activate Firebase App Check immediately after Firebase initialization
  const String recaptchaSiteKey = '6LfjCCguAAAAABXw5_CmHQo9tWvyOqUbyICJdcUx';

  if (isFirebaseReady) {
    try {
      var appCheckActivated = false;

      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        await FirebaseAppCheck.instance.activate(
          providerAndroid: kReleaseMode
              ? const AndroidPlayIntegrityProvider()
              : const AndroidDebugProvider(),
          providerApple: kReleaseMode
              ? const AppleAppAttestWithDeviceCheckFallbackProvider()
              : const AppleDebugProvider(),
        );
        appCheckActivated = true;
      } else if (kIsWeb && recaptchaSiteKey.isNotEmpty) {
        await FirebaseAppCheck.instance.activate(
          providerWeb: ReCaptchaEnterpriseProvider(recaptchaSiteKey),
        );
        appCheckActivated = true;
      }

      if (appCheckActivated) {
        await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);

        if (kDebugMode) {
          try {
            final token = await FirebaseAppCheck.instance.getToken();
            debugPrint('--- FIREBASE APP CHECK TOKEN ---');
            debugPrint('$token');
            debugPrint(
              'Register this debug token in Firebase Console > App Check > Apps > Manage Debug Tokens',
            );
            debugPrint('--------------------------------');
          } catch (e) {
            debugPrint('App Check Debug Token Error: $e');
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Firebase App Check Activation Error: $e');
      }
    }

    /// -- Setup Error reporting (Crashlytics on supported native platforms)
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      FlutterError.onError = (errorDetails) {
        FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
      };

      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }

    /// -- Load Google Maps API key from Firestore (`app_settings/google_map_api`)
    ///    and initialize native iOS / Web Maps SDK before any GoogleMap mounts.
    try {
      await GoogleMapsConfigService.initialize();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GoogleMapsConfigService startup error: $e');
      }
    }
  } else {
    AvailSplashHelper.removeSplash();
  }

  /// -- Main App
  runApp(App(isFirebaseReady: isFirebaseReady));
}

class App extends StatelessWidget {
  const App({super.key, this.isFirebaseReady});

  final bool? isFirebaseReady;

  @override
  Widget build(BuildContext context) {
    final bool ready = isFirebaseReady ?? Firebase.apps.isNotEmpty;

    if (!ready) {
      return MaterialApp(
        title: AvailTexts.appName,
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system,
        theme: AvailAppTheme.lighttheme,
        darkTheme: AvailAppTheme.darktheme,
        home: const FirebaseErrorScreen(),
      );
    }

    return GetMaterialApp(
      title: AvailTexts.appName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: AvailAppTheme.lighttheme,
      darkTheme: AvailAppTheme.darktheme,
      initialBinding: GeneralBindings(),
      initialRoute: AvailRoutes.navigationMenu,
      getPages: AppRoutes.pages,
      unknownRoute: AppRoutes.unknownRoute,
      defaultTransition: Transition.fade,
      transitionDuration: const Duration(milliseconds: 180),
    );
  }
}

class FirebaseErrorScreen extends StatelessWidget {
  const FirebaseErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 64, color: Colors.redAccent),
              const SizedBox(height: 16),
              Text(
                'Connection Failure',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Unable to initialize cloud services. Please check your internet connection and restart the app.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
