import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ludo_board.dart';
import '../ui/common.dart';
import 'home_screen.dart';

const _kTips = [
  'Roll a 1 or a 6 to bring a pawn out',
  'Stuck at home 3 turns? Your next roll is a lucky 6!',
  'Star squares are safe from capture',
  'Capture a pawn to earn an extra roll',
  'Play online with voice & video chat',
];

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..forward();
  final _tip = _kTips[math.Random().nextInt(_kTips.length)];

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  /// 0..1 progress of [t] within the window [a, b].
  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final boardW = math.min(box.maxWidth * 0.7, box.maxHeight * 0.38);
              return AnimatedBuilder(
                animation: _intro,
                builder: (context, _) {
                  final t = _intro.value;
                  final flip = Curves.easeOutBack.transform(_seg(t, 0.0, 0.4));
                  final logo = Curves.elasticOut.transform(_seg(t, 0.22, 0.62));
                  final pill = Curves.easeOutBack.transform(_seg(t, 0.4, 0.6));
                  final bottom = _seg(t, 0.45, 0.65);
                  final load = Curves.easeInOut.transform(_seg(t, 0.1, 0.95));
                  return Column(
                    // Full width, so the background fills the whole screen and everything is centred.
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(width: box.maxWidth),
                      const Spacer(flex: 3),
                      // Logo
                      Transform.scale(scale: logo, child: const OutlinedTitle('LUDO', size: 78)),
                      Transform.scale(
                        scale: pill,
                        child: Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFF6FD3FF), Color(0xFF2A7BEA)]),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 4))],
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 5, height: 1.1),
                          ),
                        ),
                      ),
                      const Spacer(flex: 1),
                      // Board flipping down onto the table
                      Opacity(
                        opacity: _seg(t, 0.0, 0.15),
                        child: Transform(
                          alignment: Alignment.center,
                          // Drops in from above, growing and straightening as it lands on the table.
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0012)
                            ..translateByDouble(0.0, -60 * (1 - flip), 0.0, 1.0)
                            ..rotateX(0.85)
                            ..rotateZ(-0.3 * (1 - flip))
                            ..scaleByDouble(0.6 + 0.4 * flip, 0.6 + 0.4 * flip, 1.0, 1.0),
                          child: Container(
                            width: boardW,
                            height: boardW,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF9A9A9A),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 30, offset: Offset(0, 22))],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(11),
                              child: CustomPaint(
                                painter: BoardPainter(
                                  tokens: const {
                                    'red': [-1, -1, -1, -1],
                                    'green': [-1, -1, -1, -1],
                                    'yellow': [-1, -1, -1, -1],
                                    'blue': [-1, -1, -1, -1],
                                  },
                                  active: kAllColors,
                                  movable: const {},
                                  current: null,
                                  names: const {},
                                  pulse: const AlwaysStoppedAnimation(0),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const Spacer(flex: 2),
                      // Loading bar with a pin riding along it
                      Opacity(
                        opacity: bottom,
                        child: Column(
                          children: [
                            _LoadBar(progress: load, width: math.min(260, box.maxWidth * 0.7)),
                            const SizedBox(height: 14),
                            Text(
                              '💡 $_tip',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(flex: 1),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LoadBar extends StatelessWidget {
  const _LoadBar({required this.progress, required this.width});
  final double progress, width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 46,
      child: CustomPaint(painter: _LoadBarPainter(progress)),
    );
  }
}

class _LoadBarPainter extends CustomPainter {
  _LoadBarPainter(this.p);
  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    const h = 14.0;
    final track = RRect.fromRectAndRadius(Rect.fromLTWH(0, size.height - h, size.width, h), const Radius.circular(h / 2));
    canvas.drawRRect(track, Paint()..color = Colors.black.withValues(alpha: 0.4));
    canvas.drawRRect(
      track,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white24,
    );
    final fillW = math.max(h, size.width * p);
    final fill = RRect.fromRectAndRadius(Rect.fromLTWH(0, size.height - h, fillW, h), const Radius.circular(h / 2));
    canvas.drawRRect(
      fill,
      Paint()..shader = const LinearGradient(colors: [Color(0xFFFFE680), kGold, Color(0xFFFF9A1F)]).createShader(fill.outerRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(3, size.height - h + 2, math.max(0, fillW - 6), h * 0.35), const Radius.circular(4)),
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );
    // A red pin standing at the end of the fill.
    drawPin(canvas, Offset(fillW - h / 2, size.height - h / 2), 34, kColorValues['red']!);
  }

  @override
  bool shouldRepaint(_LoadBarPainter old) => old.p != p;
}
