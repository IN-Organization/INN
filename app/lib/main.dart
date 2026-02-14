import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/screens/auth/login_screen.dart';
import 'package:app/screens/auth/account_type_screen.dart';
import 'package:app/screens/user/user_signup_screen.dart';
import 'package:app/screens/vendor/vendor_signup_screen.dart';
import 'package:app/screens/user/user_home_screen.dart';
import 'package:app/screens/vendor/vendor_home_screen.dart';
import 'package:app/screens/admin/admin_home_screen.dart';
import 'package:app/theme_provider.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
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
          title: 'INN Application',
          debugShowCheckedModeBanner: false,
          themeMode: themeProvider.themeMode,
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
          home: const AuthWrapper(),
        );
      },
    );
  }
}

class RootFlow extends StatefulWidget {
  const RootFlow({super.key});

  @override
  State<RootFlow> createState() => _RootFlowState();
}

class _RootFlowState extends State<RootFlow> {
  bool _showSplash = true;
  bool _showOnboarding = false;

  void _goToOnboarding() {
    setState(() {
      _showSplash = false;
      _showOnboarding = true;
    });
  }

  void _goToAuth() {
    setState(() {
      _showSplash = false;
      _showOnboarding = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return SplashScreen(onFinished: _goToOnboarding);
    }
    if (_showOnboarding) {
      return OnboardingScreen(onFinished: _goToAuth);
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
        // User is logged in
        if (snapshot.connectionState == ConnectionState.active) {
          if (snapshot.hasData && snapshot.data != null) {
            AppUser user = snapshot.data!;
            // Route based on user type - automatically detect
            if (user.userType == 'admin') {
              return AdminHomeScreen(admin: user);
            } else if (user.userType == 'vendor') {
              return VendorHomeScreen(vendor: user);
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
