import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/navigation/app_routes.dart';
import 'data/services/local_storage_service.dart';
import 'data/repositories/messaging_repository.dart';
import 'data/repositories/event_repository.dart';
import 'data/repositories/prayer_timings_repository.dart';
import 'data/repositories/jamat_override_repository.dart';
import 'data/repositories/notification_api_repository.dart';
import 'data/services/firebase_messaging_service.dart';
import 'data/services/location_search_service.dart';
import 'data/services/nearby_places_service.dart';
import 'data/services/prayer_times_service.dart';
import 'presentation/state/app_state_provider.dart';
import 'presentation/state/qibla_compass_provider.dart';
import 'presentation/state/islamic_finder_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final navigatorKey = GlobalKey<NavigatorState>();

  await Firebase.initializeApp();

  if (kDebugMode) {
    // Disable Crashlytics data collection while debugging locally
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
  } else {
    // Enable Crashlytics in production / release mode
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
  }

  // Pass all uncaught Flutter framework errors to Crashlytics
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;

  // Pass all uncaught asynchronous errors to Crashlytics
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  await FirebaseMessagingService.initialize(navigatorKey: navigatorKey);

  final initialRoute = FirebaseMessagingService.launchedFromNotification
      ? FirebaseMessagingService.initialTargetRoute
      : AppRoutes.splash;

  // Initialize Local Storage Service
  final localStorageService = await LocalStorageService.init();

  // Initialize Repositories
  final messagingRepository = HttpMessagingRepository();
  final eventRepository = HttpEventRepository();
  final prayerRepository = HttpPrayerRepository();
  final jamatOverrideRepository = HttpJamatOverrideRepository();
  final notificationApiRepository = HttpNotificationApiRepository();

  runApp(
    MultiProvider(
      providers: [
        // Providers for repositories
        Provider<LocalStorageService>.value(value: localStorageService),
        Provider<MessagingRepository>.value(value: messagingRepository),
        Provider<EventRepository>.value(value: eventRepository),
        Provider<PrayerRepository>.value(value: prayerRepository),
        Provider<NotificationApiRepository>.value(value: notificationApiRepository),

        // ChangeNotifierProviders for State Management
        ChangeNotifierProvider<AppStateProvider>(
          create: (_) => AppStateProvider(
            messagingRepository: messagingRepository,
            eventRepository: eventRepository,
            prayerRepository: prayerRepository,
            notificationApiRepository: notificationApiRepository,
          ),
        ),
        ChangeNotifierProvider<QiblaCompassProvider>(
          create: (_) => QiblaCompassProvider(),
        ),
        ChangeNotifierProvider<IslamicFinderProvider>(
          create: (_) {
            final provider = IslamicFinderProvider(
              locationSearch: LocationSearchService(),
              prayerTimes: PrayerTimesService(
                jamatOverrideRepository: jamatOverrideRepository,
              ),
              nearbyPlaces: NearbyPlacesService(),
            );
            provider.initPreferences();
            return provider;
          },
        ),
      ],
      child: MyApp(
        navigatorKey: navigatorKey,
        initialRoute: initialRoute,
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.navigatorKey,
    required this.initialRoute,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system, // Dynamically toggle based on OS settings
      initialRoute: initialRoute,
      onGenerateRoute: AppRoutes.generateRoute,
    );
  }
}
