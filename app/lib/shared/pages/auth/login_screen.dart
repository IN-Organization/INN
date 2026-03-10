import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/api_client.dart';
import 'package:app/widgets/auth_widgets.dart';
import 'package:app/app_colors.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onLoginSuccess;
  final VoidCallback onNavigateToSignUp;

  const LoginScreen({
    Key? key,
    required this.onLoginSuccess,
    required this.onNavigateToSignUp,
  }) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _googleLoading = false;
  bool _obscurePassword = true;
  String? _credentialErrorMessage;
  bool _showEmailError = false;
  bool _showPasswordError = false;

  final AuthService _authService = AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Extracts a user-facing message from any error (auth, server, or network).
  static String _userFacingMessage(Object e) {
    final s = e.toString();
    return s.replaceFirst(RegExp(r'^Exception:\s*'), '');
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _credentialErrorMessage = null;
      _showEmailError = false;
      _showPasswordError = false;
    });

    try {
      await _authService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      // Print Firebase ID token to console so you can copy it (e.g. for Postman/backend testing)
      await ApiClient.printFirebaseIdTokenForCopy();
      widget.onLoginSuccess();
    } catch (e) {
      final errorMessage = _userFacingMessage(e);
      // Check if it's a credential error (wrong email/password)
      final isCredentialError = errorMessage.contains('password') ||
          errorMessage.contains('email') ||
          errorMessage.contains('incorrect') ||
          errorMessage.toLowerCase().contains('invalid');

      setState(() {
        if (isCredentialError) {
          _credentialErrorMessage =
              'Incorrect email or password. Please try again.';
          _showEmailError = true;
          _showPasswordError = true;
        } else {
          _credentialErrorMessage = errorMessage;
          _showPasswordError = true;
        }
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }
    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
      return 'Please enter a valid email';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    return null;
  }

  Future<void> _loginWithGoogle() async {
    setState(() {
      _googleLoading = true;
      _credentialErrorMessage = null;
      _showEmailError = false;
      _showPasswordError = false;
    });

    try {
      await _authService.signInWithGoogle(userType: 'user');
      widget.onLoginSuccess();
    } catch (e) {
      setState(() {
        _credentialErrorMessage = _userFacingMessage(e);
        _showPasswordError = true;
      });
    } finally {
      setState(() {
        _googleLoading = false;
      });
    }
  }

  void _onAppleLogin() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Apple Sign In coming soon')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height -
                  MediaQuery.of(context).padding.top -
                  MediaQuery.of(context).padding.bottom,
            ),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 48),
                      // IN logo
                      Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          height: 56,
                          child: Image.asset(
                            'assets/Logo.png',
                            fit: BoxFit.fitHeight,
                            alignment: Alignment.centerLeft,
                          ),
                        ),
                      ),
                      const SizedBox(height: 48),
                      // Welcome Back
                      Text(
                        'Welcome Back',
                        style: GoogleFonts.poppins(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Login to your account',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 32),
                      CustomTextField(
                        label: 'Email Address',
                        hintText: 'example@email.com',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        validator: _validateEmail,
                        hasError: _showEmailError,
                        onChanged: (_) {
                          if (_showEmailError) {
                            setState(() {
                              _showEmailError = false;
                              _credentialErrorMessage = null;
                            });
                          }
                        },
                      ),
                      CustomTextField(
                        label: 'Password',
                        hintText: 'Enter your password',
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        suffixIcon: IconButton(
                          icon: SvgPicture.asset(
                            _obscurePassword
                                ? 'assets/password eye closed.svg'
                                : 'assets/password eye opned.svg',
                            width: 18,
                            height: 18,
                            colorFilter: const ColorFilter.mode(
                              Color(0xFF9CA3AF),
                              BlendMode.srcIn,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        validator: _validatePassword,
                        hasError: _showPasswordError,
                        errorMessage: _credentialErrorMessage,
                        onChanged: (_) {
                          if (_showPasswordError) {
                            setState(() {
                              _showPasswordError = false;
                              _credentialErrorMessage = null;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(
                          onTap: () async {
                            final email = _emailController.text.trim();
                            if (email.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Enter your email above first'),
                                ),
                              );
                              return;
                            }
                            try {
                              await _authService.resetPassword(email: email);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Password reset email sent to $email. If you do not see it, please also check your spam or junk folder.',
                                  ),
                                ),
                              );
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e.toString().replaceFirst(
                                          RegExp(r'^Exception:\\s*'),
                                          '',
                                        ),
                                  ),
                                ),
                              );
                            }
                          },
                          child: Text(
                            'Forgot Password?',
                            style: TextStyle(
                                color: innGreen, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                      const Spacer(),
                      CustomButton(
                        text: 'Login',
                        onPressed: _login,
                        isLoading: _isLoading,
                        backgroundColor: innGreen,
                      ),
                      const AuthOrDivider(),
                      GoogleSignInButton(
                        label: 'Login with Google',
                        onPressed: _loginWithGoogle,
                        isLoading: _googleLoading,
                      ),
                      const SizedBox(height: 12),
                      SocialSignInButton(
                        label: 'Login with Apple',
                        icon: const Icon(Icons.apple,
                            size: 24, color: Colors.black),
                        onPressed: _onAppleLogin,
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              "Don't have an account? ",
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 14,
                              ),
                            ),
                            GestureDetector(
                              onTap: widget.onNavigateToSignUp,
                              child: const Text(
                                'Sign up',
                                style: TextStyle(
                                  color: innGreen,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
