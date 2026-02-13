import 'dart:async';

import 'package:app/app_colors.dart';
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1800), widget.onFinished);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF00C0A7),
              Color(0xFFEFFFFC),
            ],
            stops: [0.0, 0.85],
          ),
        ),
        child: Center(
          child: Text(
            'INN',
            style: TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.w800,
              color: innGreen,
              letterSpacing: 2,
            ),
          ),
        ),
      ),
    );
  }
}

