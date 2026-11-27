import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import 'homePage.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _progressController;

  late Animation<double> _logoAnimation;

  Timer? _navigationTimer;

  static const Color red = Color(0xFFE53935);
  static const Color darkRed = Color(0xFFC90012);
  static const Color black = Color(0xFF171717);

  @override
  void initState() {
    super.initState();

    // Logo pulsating animation.
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _logoAnimation = Tween<double>(
      begin: 0.90,
      end: 1.05,
    ).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: Curves.easeInOut,
      ),
    );

    // Loading progress animation.
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    _logoController.repeat(reverse: true);
    _progressController.forward();

    // Navigate to HomePage after 4 seconds.
    _navigationTimer = Timer(
      const Duration(seconds: 4),
          () {
        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const HomePage(),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _logoController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),

            // Animated FundyList logo.
            AnimatedBuilder(
              animation: _logoAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: _logoAnimation.value,
                  child: child,
                );
              },
              child: Image.asset(
                'assets/logo.png',
                height: 115,
                width: 115,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.handyman_rounded,
                    size: 100,
                    color: red,
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // App name.
            const Text(
              'FundyList',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: black,
                letterSpacing: 1,
              ),
            ),

            const SizedBox(height: 8),

            // App tagline.
            const Text(
              'Your Marketplace. Your Professionals.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey,
                letterSpacing: 0.4,
              ),
            ),

            const SizedBox(height: 15),

            // Lottie profile animation.
            SizedBox(
              height: 145,
              width: 180,
              child: Lottie.asset(
                'assets/animations/profile.json',
                fit: BoxFit.contain,
                repeat: true,
                animate: true,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.person_pin_circle_rounded,
                    size: 85,
                    color: red,
                  );
                },
              ),
            ),

            const Spacer(flex: 2),

            // Animated loading progress section.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 35),
              child: AnimatedBuilder(
                animation: _progressController,
                builder: (context, child) {
                  final percentage =
                  (_progressController.value * 100).round();

                  return Column(
                    children: [
                      // Loading percentage and label.
                      Row(
                        mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'LOADING EXPERIENCE',
                            style: TextStyle(
                              color: black,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            '$percentage%',
                            style: const TextStyle(
                              color: red,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Progress bar.
                      Container(
                        height: 17,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(30),
                          child: Stack(
                            children: [
                              FractionallySizedBox(
                                widthFactor:
                                _progressController.value,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFFF7043),
                                        red,
                                        darkRed,
                                      ],
                                    ),
                                    borderRadius:
                                    BorderRadius.circular(30),
                                    boxShadow: [
                                      BoxShadow(
                                        color: red.withOpacity(0.35),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 17),

                      // Loading status.
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            height: 13,
                            width: 13,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                              AlwaysStoppedAnimation<Color>(red),
                            ),
                          ),

                          const SizedBox(width: 10),

                          Text(
                            percentage >= 100
                                ? 'READY TO GO!'
                                : 'GETTING THINGS READY...',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 40),

            // Copyright.
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                '© 2026 FundyList. All Rights Reserved.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                  letterSpacing: 0.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
