import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/common.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  int _face = 1;

  @override
  void initState() {
    super.initState();
    _spin.addListener(() {
      final f = (_spin.value * 6).floor() + 1;
      if (f != _face) setState(() => _face = f);
    });
    _intro.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 500),
            pageBuilder: (_, __, ___) => const HomeScreen(),
            transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: Center(
          child: AnimatedBuilder(
            animation: _intro,
            builder: (context, _) {
              final logo = Curves.elasticOut.transform((_intro.value / 0.5).clamp(0, 1));
              final fadeIn = (_intro.value / 0.3).clamp(0.0, 1.0);
              return Opacity(
                opacity: fadeIn,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.rotate(
                      angle: _spin.value * 2 * math.pi,
                      child: DiceView(face: _face, enabled: false, rolling: false, pulse: _spin, onTap: () {}, size: 84),
                    ),
                    const SizedBox(height: 26),
                    Transform.scale(scale: logo, child: const OutlinedTitle('LUDO', size: 76)),
                    const SizedBox(height: 4),
                    Transform.scale(
                      scale: logo,
                      child: const OutlinedTitle('LIVE', size: 36, colors: [Colors.white, Color(0xFF9EE7FF), Color(0xFF3FA9F5)]),
                    ),
                    const SizedBox(height: 50),
                    SizedBox(
                      width: 220,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: _intro.value,
                          minHeight: 12,
                          backgroundColor: Colors.black38,
                          valueColor: const AlwaysStoppedAnimation(kGold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Loading…',
                      style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
