import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/shared/pages/onboarding/onboarding_screen.dart';
import 'package:app/shared/pages/auth/login_screen.dart';
import 'package:app/shared/pages/auth/account_type_screen.dart';
import 'package:app/user/pages/user_signup_screen.dart';
import 'package:app/vendor/pages/vendor_signup_screen.dart';
import 'package:app/vendor/pages/vendor_onboarding_screen.dart';
import 'package:app/user/pages/user_home_screen.dart';
import 'package:app/vendor/pages/vendor_home_screen.dart';
import 'package:app/admin/pages/admin_home_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:app/theme_provider.dart';
import 'package:app/config/api_config.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // .env missing (e.g. fresh clone); app will use --dart-define or default URL
  }
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  debugPrint('IN API URL: $kInnApiBaseUrl');
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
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
          themeMode: themeProvider.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 350),
          themeAnimationCurve: Curves.easeInOut,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF02c0a7),
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: Colors.white,
            cardColor: const Color(0xFFEDF2F5),
            textTheme: GoogleFonts.poppinsTextTheme(),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF02c0a7),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: Colors.black,
            cardColor: const Color(0xFF181818),
            textTheme: GoogleFonts.poppinsTextTheme(
              ThemeData.dark().textTheme,
            ).apply(
              bodyColor: Colors.white,
              displayColor: Colors.white,
            ),
            useMaterial3: true,
          ),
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
        body: Center(
          child: CircularProgressIndicator(
            color: Colors.white,
          ),
        ),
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
  String _currentScreen =
      'login'; // 'login', 'account_type', 'user_signup', or 'vendor_signup'
  /// After vendor completes onboarding, hold updated vendor until next rebuild.
  AppUser? _cachedVendor;

  @override
  void initState() {
    super.initState();
    _authStream = _authService.authStateChanges();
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
        // User is logged in
        if (snapshot.connectionState == ConnectionState.active) {
          if (snapshot.hasData && snapshot.data != null) {
            AppUser user = snapshot.data!;
            // Route based on user type - automatically detect
            if (user.userType == 'admin') {
              return AdminHomeScreen(admin: user);
            } else if (user.userType == 'vendor') {
              final vendor =
                  (_cachedVendor != null && _cachedVendor!.uid == user.uid)
                      ? _cachedVendor!
                      : user;
              if (!VendorOnboardingScreen.isComplete(vendor)) {
                return VendorOnboardingScreen(
                  vendor: vendor,
                  onComplete: (updated) {
                    setState(() => _cachedVendor = updated);
                  },
                );
              }
              return VendorHomeScreen(vendor: vendor);
            } else {
              return UserHomeScreen(user: user);
            }
          }

          // User is not logged in - show auth screens
          return _buildAuthScreen();
        }

        // Loading state
        return const Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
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
          onLoginSuccess: () {
            setState(() {
              _currentScreen = 'login';
            });
          },
          onNavigateToSignUp: () {
            setState(() {
              _currentScreen = 'account_type';
            });
          },
        );
    }
  }
}
