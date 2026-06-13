import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/shared/pages/onboarding/onboarding_screen.dart';
import 'package:app/shared/pages/auth/login_screen.dart';
import 'package:app/shared/pages/auth/account_type_screen.dart';
import 'package:app/user/pages/user_signup_screen.dart';
import 'package:app/vendor/pages/vendor_signup_screen.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/user_home_screen.dart';
import 'package:app/user/user_notification_provider.dart';
import 'package:app/vendor/pages/vendor_home_screen.dart';
import 'package:app/admin/pages/admin_home_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:app/theme_provider.dart';
import 'package:app/app_theme.dart';
import 'package:app/config/api_config.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/inn_route_observer.dart';
import 'package:app/inn_webview_platform.dart';
import 'package:app/vendor/vendor_language_controller.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'firebase_options.dart';
import 'package:app/push/push_notification_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ensureWebViewPlatformRegistered();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // .env missing (e.g. fresh clone); app will use --dart-define or default URL
  }
  final themeProvider = ThemeProvider();
  await Future.wait<void>([
    Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ),
    themeProvider.loadFromPrefs(),
    initializeDateFormatting('en'),
    initializeDateFormatting('ar'),
  ]);
  debugPrint('IN API URL: $kInnApiBaseUrl');
  // Initialize push (best-effort). In-app notifications remain source of truth.
  unawaited(PushNotificationManager.instance.initialize(api: InnApiService()));
  runApp(
    ChangeNotifierProvider(
      create: (_) => themeProvider,
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return MaterialApp(
          title: 'IN',
          debugShowCheckedModeBanner: false,
          navigatorObservers: [innRouteObserver],
          themeMode: themeProvider.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 350),
          themeAnimationCurve: Curves.easeInOut,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const AppStartupWrapper(),
        );
      },
    );
  }
}

class AppStartupWrapper extends StatefulWidget {
  const AppStartupWrapper({super.key});

  @override
  State<AppStartupWrapper> createState() => _AppStartupWrapperState();
}

class _AppStartupWrapperState extends State<AppStartupWrapper> {
  bool _showOnboarding = false;
  bool _checkingOnboarding = true;

  @override
  void initState() {
    super.initState();
    _checkOnboardingStatus();
  }

  Future<void> _checkOnboardingStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeenOnboarding = prefs.getBool('hasSeenOnboarding') ?? false;

    setState(() {
      _showOnboarding = !hasSeenOnboarding;
      _checkingOnboarding = false;
    });
  }

  Future<void> _onOnboardingFinished() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenOnboarding', true);

    setState(() {
      _showOnboarding = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingOnboarding) {
      return const Scaffold(
        backgroundColor: Color(0xFF02c0a7),
        body: InnSplashBrandSkeleton(),
      );
    }

    if (_showOnboarding) {
      return OnboardingScreen(onFinished: _onOnboardingFinished);
    }

    return const AuthWrapper();
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final AuthService _authService = AuthService();
  late Stream<AppUser?> _authStream;
  /// Avoid spamming debug logs on every [StreamBuilder] rebuild (e.g. hot reload).
  String? _debugLoggedHomeShellUid;
  String _currentScreen =
      'login'; // 'login', 'account_type', 'user_signup', or 'vendor_signup'
  /// After vendor completes onboarding, hold updated vendor until next rebuild.
  AppUser? _cachedVendor;

  /// Merged in when [AuthService.refreshCurrentUser] runs (StreamBuilder alone won’t update).
  AppUser? _profileOverride;

  @override
  void initState() {
    super.initState();
    AuthService.onProfileRefreshed = (AppUser? u) {
      if (!mounted) return;
      setState(() => _profileOverride = u);
    };
    _authStream = _authService.authStateChanges();
  }

  @override
  void dispose() {
    AuthService.onProfileRefreshed = null;
    super.dispose();
  }

  Widget _homeForAppUser(AppUser user) {
    // Vendor Arabic UI must not leak into user/admin shells (shared widgets use vendorText).
    if (user.userType != 'vendor') {
      VendorLanguageController.setLanguageCode('en');
    }
    if (user.userType == 'admin') {
      return AdminHomeScreen(admin: user);
    }
    if (user.userType == 'vendor') {
      final vendor =
          (_cachedVendor != null && _cachedVendor!.uid == user.uid)
              ? _cachedVendor!
              : user;
      return ChangeNotifierProvider<UserNotificationProvider>(
        create: (_) {
          final p = UserNotificationProvider(InnApiService());
          unawaited(p.refreshUnreadCount());
          return p;
        },
        child: VendorHomeScreen(
          vendor: vendor,
          onVendorUpdated: (updated) {
            setState(() => _cachedVendor = updated);
          },
        ),
      );
    }
    return ChangeNotifierProvider<UserNotificationProvider>(
      create: (_) {
        final p = UserNotificationProvider(InnApiService());
        // Badge only: unread-count API (no notification list) when home shell first mounts.
        unawaited(p.refreshUnreadCount());
        return p;
      },
      child: UserHomeScreen(user: user),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('IN Auth stream error: ${snapshot.error}');
          return _buildAuthScreen();
        }

        final AppUser? fromStream = snapshot.data;
        if (fromStream == null) {
          if (_profileOverride != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _profileOverride = null);
            });
          }
        }
        final AppUser? appUser = fromStream != null &&
                _profileOverride != null &&
                _profileOverride!.uid == fromStream.uid
            ? _profileOverride
            : fromStream;
        if (appUser != null) {
          if (kDebugMode && _debugLoggedHomeShellUid != appUser.uid) {
            _debugLoggedHomeShellUid = appUser.uid;
            debugPrint(
              '[IN perf] AuthWrapper: AppUser ready → home shell '
              '(type=${appUser.userType}) t=${DateTime.now().toIso8601String()}',
            );
          }
          return _homeForAppUser(appUser);
        }
        _debugLoggedHomeShellUid = null;

        // Firebase session exists but profile is still loading (asyncMap in flight)
        final firebaseUser = FirebaseAuth.instance.currentUser;
        if (firebaseUser != null &&
            snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: const SafeArea(
              child: InnAuthBootstrapSkeleton(),
            ),
          );
        }

        // Stream has settled: no AppUser → show login/sign-up (or profile fetch returned null)
        if (snapshot.connectionState == ConnectionState.active) {
          return _buildAuthScreen();
        }

        // Initial subscription / first frame
        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: const SafeArea(
            child: InnAuthBootstrapSkeleton(),
          ),
        );
      },
    );
  }

  Widget _buildAuthScreen() {
    switch (_currentScreen) {
      case 'account_type':
        return AccountTypeScreen(
          onUserSelected: () {
            setState(() {
              _currentScreen = 'user_signup';
            });
          },
          onVendorSelected: () {
            setState(() {
              _currentScreen = 'vendor_signup';
            });
          },
          onNavigateToLogin: () {
            setState(() {
              _currentScreen = 'login';
            });
          },
        );
      case 'user_signup':
        return UserSignUpScreen(
          onSignUpSuccess: () {
            setState(() {
              _currentScreen = 'login';
            });
          },
          onNavigateToLogin: () {
            setState(() {
              _currentScreen = 'login';
            });
          },
        );
      case 'vendor_signup':
        return VendorSignUpScreen(
          onSignUpSuccess: () {
            setState(() {
              _currentScreen = 'login';
            });
          },
          onNavigateToLogin: () {
            setState(() {
              _currentScreen = 'login';
            });
          },
        );
      case 'login':
      default:
        return LoginScreen(
          // Home is driven by authStateChanges + backend profile; avoid setState here —
          // it rebuilt with a stale stream snapshot before asyncMap emitted AppUser.
          onLoginSuccess: () {},
          onNavigateToSignUp: () {
            setState(() {
              _currentScreen = 'account_type';
            });
          },
        );
    }
  }
}
