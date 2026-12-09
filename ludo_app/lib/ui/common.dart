import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/ads.dart';
import '../core/settings.dart';
import '../ludo_board.dart';

const kBgTop = Color(0xFF2B1B6B);
const kBgBottom = Color(0xFF0C0A2E);
const kGold = Color(0xFFFFC93C);

/* ---------------- background ---------------- */

class GameBackground extends StatelessWidget {
  const GameBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment(0, -0.6), radius: 1.3, colors: [Color(0xFF4A2FA8), kBgTop, kBgBottom], stops: [0, .45, 1]),
      ),
      child: CustomPaint(painter: _PatternPainter(), child: child),
    );
  }
}

class _PatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(3);
    final p = Paint()..color = Colors.white.withValues(alpha: 0.05);
    for (var i = 0; i < 26; i++) {
      final c = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final s = 14.0 + rnd.nextDouble() * 22;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rnd.nextDouble() * math.pi);
      if (i.isEven) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s, height: s), Radius.circular(s * .2)), p);
      } else {
        _star(canvas, s * .5, p);
      }
      canvas.restore();
    }
  }

  void _star(Canvas canvas, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * .45;
      final a = -math.pi / 2 + i * math.pi / 5;
      i == 0 ? path.moveTo(math.cos(a) * rad, math.sin(a) * rad) : path.lineTo(math.cos(a) * rad, math.sin(a) * rad);
    }
    canvas.drawPath(path..close(), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/* ---------------- text ---------------- */

/// Chunky game title text with an outline.
class OutlinedTitle extends StatelessWidget {
  const OutlinedTitle(this.text, {super.key, this.size = 40, this.colors = const [Color(0xFFFFE680), kGold, Color(0xFFFF9A1F)]});
  final String text;
  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: size, fontWeight: FontWeight.w900, letterSpacing: size * 0.06, height: 1);
    return Stack(
      children: [
        Text(
          text,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.16
              ..color = const Color(0xFF3A1A00),
          ),
        ),
        ShaderMask(
          shaderCallback: (r) => LinearGradient(colors: colors, begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(r),
          child: Text(text, style: style.copyWith(color: Colors.white)),
        ),
      ],
    );
  }
}

/* ---------------- buttons ---------------- */

/// A big 3D-looking menu button that presses down and clicks.
class GlossyButton extends StatefulWidget {
  const GlossyButton({
    super.key,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.color = const Color(0xFF2ECC71),
    this.height = 74,
    this.fontSize = 22,
  });

  final String label;
  final String? subtitle;
  final String? icon; // emoji
  final Color color;
  final VoidCallback? onTap;
  final double height, fontSize;

  @override
  State<GlossyButton> createState() => _GlossyButtonState();
}

class _GlossyButtonState extends State<GlossyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final c = enabled ? widget.color : Colors.grey.shade600;
    final dark = Color.lerp(c, Colors.black, 0.4)!;
    final light = Color.lerp(c, Colors.white, 0.35)!;
    const depth = 6.0;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              Sfx.play(Snd.click);
              Sfx.haptic();
              widget.onTap!();
            }
          : null,
      child: SizedBox(
        height: widget.height + depth,
        child: Stack(
          children: [
            Positioned.fill(
              top: depth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: dark,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 6))],
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 70),
              left: 0,
              right: 0,
              top: _down ? depth : 0,
              height: widget.height,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, c]),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 2),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    if (widget.icon != null) ...[
                      Container(
                        width: widget.height * 0.66,
                        height: widget.height * 0.66,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.18), shape: BoxShape.circle),
                        child: Text(widget.icon!, style: TextStyle(fontSize: widget.height * 0.34)),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: widget.icon != null ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                        children: [
                          Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: widget.fontSize,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.5,
                              shadows: [Shadow(color: dark, offset: const Offset(0, 2), blurRadius: 0)],
                            ),
                          ),
                          if (widget.subtitle != null)
                            Text(
                              widget.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Round icon button for top bars.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.size = 46, this.badge});
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              Sfx.play(Snd.click);
              onTap!();
            },
      child: Badge(
        isLabelVisible: (badge ?? 0) > 0,
        label: Text('${badge ?? 0}'),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [Color(0xFF6A4FE0), Color(0xFF3B2596)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            border: Border.all(color: Colors.white24, width: 2),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 3))],
          ),
          child: Icon(icon, color: onTap == null ? Colors.white38 : Colors.white, size: size * 0.5),
        ),
      ),
    );
  }
}

/* ---------------- avatar ---------------- */

class AvatarBadge extends StatelessWidget {
  const AvatarBadge({super.key, required this.avatar, this.color, this.size = 56, this.glow = 0, this.dim = false});
  final String avatar;
  final Color? color;
  final double size;
  final double glow; // 0..1
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final c = color ?? kGold;
    return Opacity(
      opacity: dim ? 0.45 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.26),
          gradient: LinearGradient(colors: [Color.lerp(c, Colors.white, .35)!, c], begin: Alignment.topLeft, end: Alignment.bottomRight),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            const BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 3)),
            if (glow > 0)
              BoxShadow(
                color: c.withValues(alpha: 0.5 + 0.4 * glow),
                blurRadius: 8 + 16 * glow,
                spreadRadius: 2 * glow,
              ),
          ],
        ),
        child: Text(avatar, style: TextStyle(fontSize: size * 0.55)),
      ),
    );
  }
}

/* ---------------- dice ---------------- */

/// A 3D-looking dice. Glows (and bobs) when it's your turn to roll.
class DiceView extends StatelessWidget {
  const DiceView({
    super.key,
    required this.face,
    required this.enabled,
    required this.rolling,
    required this.pulse,
    required this.onTap,
    this.size = 60,
    this.color,
  });

  final int face;
  final bool enabled, rolling;
  final Animation<double> pulse;
  final VoidCallback onTap;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, _) {
        final wave = math.sin(pulse.value * 2 * math.pi);
        final glow = enabled ? 0.5 + 0.5 * wave : 0.0;
        final angle = rolling ? (math.Random().nextDouble() - 0.5) * 1.2 : 0.0;
        final lift = enabled ? -3.0 * (0.5 + 0.5 * wave) : 0.0;
        final scale = rolling ? 0.9 + math.Random().nextDouble() * 0.2 : 1.0;
        return GestureDetector(
          onTap: enabled ? onTap : null,
          child: Transform.translate(
            offset: Offset(0, lift),
            child: Transform.rotate(
              angle: angle,
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(size * 0.22),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Colors.white, Color(0xFFE6E6F0), Color(0xFFC9C9DA)],
                    ),
                    border: Border.all(color: color ?? Colors.white, width: enabled ? 3 : 1.5),
                    boxShadow: [
                      const BoxShadow(color: Color(0xFF8E8EA8), offset: Offset(0, 4)),
                      const BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 6)),
                      if (enabled)
                        BoxShadow(
                          color: (color ?? kGold).withValues(alpha: 0.4 + 0.5 * glow),
                          blurRadius: 10 + 16 * glow,
                          spreadRadius: 1 + 3 * glow,
                        ),
                    ],
                  ),
                  child: CustomPaint(painter: _DicePainter(face)),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DicePainter extends CustomPainter {
  _DicePainter(this.face);
  final int face;

  static const _pips = {
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final pad = size.width * 0.12;
    final cell = (size.width - pad * 2) / 3;
    final r = size.width * (face == 1 ? 0.12 : 0.085);
    for (final i in _pips[face] ?? const <int>[]) {
      final c = Offset(pad + (i % 3 + 0.5) * cell, pad + (i ~/ 3 + 0.5) * cell);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: face == 1 ? const [Color(0xFFFF5A5A), Color(0xFFB00020)] : const [Color(0xFF4A4A6A), Color(0xFF15152A)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_DicePainter old) => old.face != face;
}

/* ---------------- confetti ---------------- */

class Confetti extends StatefulWidget {
  const Confetti({super.key});
  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  final _parts = List.generate(70, (i) {
    final r = math.Random(i);
    return (
      x: r.nextDouble(),
      speed: 0.25 + r.nextDouble() * 0.5,
      phase: r.nextDouble(),
      size: 5 + r.nextDouble() * 7,
      color: [...kColorValues.values, kGold, Colors.pinkAccent][r.nextInt(6)],
      spin: r.nextDouble() * 6,
    );
  });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_parts, _c.value), size: Size.infinite),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.parts, this.t);
  final List<({double x, double speed, double phase, double size, Color color, double spin})> parts;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in parts) {
      final prog = (t * p.speed * 2 + p.phase) % 1.0;
      final y = prog * (size.height + 40) - 20;
      final x = p.x * size.width + math.sin((prog + p.phase) * 8) * 18;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(prog * p.spin * 2 * math.pi);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55), Paint()..color = p.color);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => true;
}

/* ---------------- fireworks ---------------- */

class _Spark {
  _Spark(this.angle, this.speed, this.size, this.color);
  final double angle, speed, size;
  final Color color;
}

class _Rocket {
  _Rocket(this.start, this.x0, this.target, this.sparks, this.ring);
  final double start, x0;
  final Offset target; // fractions of the area
  final List<_Spark> sparks;
  final bool ring; // ring burst instead of a filled sphere
  bool boomed = false;
}

/// Rockets that shoot up and burst into coloured sparks (with sound).
/// [loop] keeps launching until removed; otherwise it plays once and goes quiet.
class Fireworks extends StatefulWidget {
  const Fireworks({
    super.key,
    this.rockets = 6,
    this.duration = const Duration(milliseconds: 3800),
    this.loop = false,
    this.colors,
    this.sound = true,
    this.area = const Rect.fromLTRB(0.15, 0.12, 0.85, 0.5),
    this.scale = 1.0,
  });

  final int rockets;
  final Duration duration;
  final bool loop, sound;
  final List<Color>? colors;

  /// Where bursts happen, as fractions of the widget's size.
  final Rect area;

  /// Burst size multiplier.
  final double scale;

  @override
  State<Fireworks> createState() => _FireworksState();
}

class _FireworksState extends State<Fireworks> with SingleTickerProviderStateMixin {
  static const _rise = 0.6, _life = 1.6;
  final _rnd = math.Random();
  final List<_Rocket> _rockets = [];
  late final Ticker _ticker;
  double _t = 0, _nextSpawn = 0;
  int _booms = 0;

  List<Color> get _palette =>
      widget.colors ??
      const [Color(0xFFFF4D4D), Color(0xFF3DDC84), Color(0xFFFFD23F), Color(0xFF4DA3FF), kGold, Color(0xFFFF6FD8), Color(0xFF5CF2FF)];

  @override
  void initState() {
    super.initState();
    if (!widget.loop) {
      final span = math.max(0.2, widget.duration.inMilliseconds / 1000 - _rise - _life);
      for (var i = 0; i < widget.rockets; i++) {
        _rockets.add(_make(i == 0 ? 0 : span * i / widget.rockets + _rnd.nextDouble() * 0.15));
      }
    }
    _ticker = createTicker(_tick)..start();
  }

  _Rocket _make(double start) {
    final a = widget.area;
    final target = Offset(a.left + _rnd.nextDouble() * a.width, a.top + _rnd.nextDouble() * a.height);
    final c1 = _palette[_rnd.nextInt(_palette.length)];
    final c2 = _rnd.nextBool() ? Colors.white : _palette[_rnd.nextInt(_palette.length)];
    final ring = _rnd.nextDouble() < 0.3;
    final n = 46 + _rnd.nextInt(22);
    final sparks = [
      for (var i = 0; i < n; i++)
        _Spark(
          i / n * 2 * math.pi + _rnd.nextDouble() * 0.12,
          ring ? 0.9 + _rnd.nextDouble() * 0.1 : 0.35 + _rnd.nextDouble() * 0.65,
          1.6 + _rnd.nextDouble() * 1.6,
          i.isEven ? c1 : c2,
        ),
    ];
    return _Rocket(start, target.dx + (_rnd.nextDouble() - 0.5) * 0.15, target, sparks, ring);
  }

  void _tick(Duration elapsed) {
    _t = elapsed.inMicroseconds / 1e6;
    if (widget.loop) {
      if (_t >= _nextSpawn) {
        _rockets.add(_make(_t));
        if (_rnd.nextDouble() < 0.35) _rockets.add(_make(_t + 0.12));
        _nextSpawn = _t + 0.45 + _rnd.nextDouble() * 0.6;
      }
      _rockets.removeWhere((r) => _t > r.start + _rise + _life);
    } else if (_t > widget.duration.inMilliseconds / 1000 + 0.2) {
      _ticker.stop();
    }
    for (final r in _rockets) {
      if (!r.boomed && _t >= r.start + _rise) {
        r.boomed = true;
        // Don't stack more than a few bangs at once.
        if (widget.sound && _booms++ < (widget.loop ? 10 : 6)) Sfx.play(Snd.firework, volume: 0.75);
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _FireworksPainter(_rockets, _t, widget.scale), size: Size.infinite),
    ),
  );
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.rockets, this.t, this.scale);
  final List<_Rocket> rockets;
  final double t, scale;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height) * 0.34 * scale;
    final glow = Paint();
    final dot = Paint();
    for (final r in rockets) {
      final age = t - r.start;
      if (age < 0) continue;
      final target = Offset(r.target.dx * size.width, r.target.dy * size.height);
      if (age < _FireworksState._rise) {
        // Rising rocket with a fading trail.
        final k = age / _FireworksState._rise;
        final from = Offset(r.x0 * size.width, size.height + 10);
        for (var j = 0; j < 7; j++) {
          final kk = math.max(0.0, k - j * 0.035);
          final e = 1 - math.pow(1 - kk, 2.4).toDouble();
          final p = Offset.lerp(from, target, e)!;
          dot.color = Color.lerp(Colors.white, kGold, j / 7)!.withValues(alpha: (1 - j / 7) * 0.9);
          canvas.drawCircle(p, 2.6 - j * 0.25, dot);
        }
        continue;
      }
      final b = age - _FireworksState._rise;
      if (b > _FireworksState._life) continue;
      final life = b / _FireworksState._life;
      // Flash.
      if (b < 0.18) {
        final fr = unit * (0.15 + b * 2.5);
        canvas.drawCircle(
          target,
          fr,
          Paint()
            ..shader = RadialGradient(
              colors: [
                Colors.white.withValues(alpha: 0.9 * (1 - b / 0.18)),
                Colors.transparent,
              ],
            ).createShader(Rect.fromCircle(center: target, radius: fr)),
        );
      }
      final spread = 1 - math.exp(-3.2 * b);
      final drop = 0.18 * unit * b * b;
      final fade = math.pow(1 - life, 1.4).toDouble();
      for (final s in r.sparks) {
        final dir = Offset(math.cos(s.angle), math.sin(s.angle));
        final dist = unit * s.speed * spread;
        final p = target + dir * dist + Offset(0, drop);
        // Tail follows the spark's speed, so it shrinks as the spark slows.
        final vel = 3.2 * math.exp(-3.2 * b);
        final tail = p - dir * (unit * s.speed * vel * 0.07 + s.size);
        // Twinkle near the end.
        final tw = life > 0.55 ? (0.45 + 0.55 * math.sin(t * 38 + s.angle * 13).abs()) : 1.0;
        final a = (fade * tw).clamp(0.0, 1.0);
        final sz = s.size * (1.1 - life * 0.5);
        glow
          ..color = s.color.withValues(alpha: 0.6 * a)
          ..strokeWidth = sz * 2.6
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.plus;
        canvas.drawLine(tail, p, glow);
        dot
          ..color = Color.lerp(s.color, Colors.white, 0.25)!.withValues(alpha: a)
          ..blendMode = BlendMode.plus;
        canvas.drawCircle(p, sz, dot);
        canvas.drawCircle(p, sz * 0.45, Paint()..color = Colors.white.withValues(alpha: a));
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => true;
}

/* ---------------- dialogs ---------------- */

class GamePanel extends StatelessWidget {
  const GamePanel({super.key, required this.child, this.title});
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 380),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(colors: [Color(0xFF5B3FD0), Color(0xFF2E1D86)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        border: Border.all(color: kGold, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 10))],
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[OutlinedTitle(title!, size: 26), const SizedBox(height: 14)],
          child,
        ],
      ),
    );
  }
}

Future<T?> showGameDialog<T>(BuildContext context, {required Widget child, String? title, bool dismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'dialog',
    barrierColor: Colors.black.withValues(alpha: 0.6),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) => SafeArea(
      child: Padding(
        // Lift the dialog above the keyboard and let it scroll if space is tight.
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Material(
              type: MaterialType.transparency,
              child: GamePanel(title: title, child: child),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (ctx, a, _, child) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: a, child: child),
    ),
  );
}

Future<bool> confirmExit(BuildContext context, {String message = 'Leave this game? Progress will be lost.'}) async {
  final r = await showGameDialog<bool>(
    context,
    title: 'PAUSED',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: Colors.white),
        ),
        const SizedBox(height: 18),
        GlossyButton(label: 'RESUME', height: 54, fontSize: 18, onTap: () => Navigator.pop(context, false)),
        const SizedBox(height: 10),
        GlossyButton(label: 'EXIT', height: 54, fontSize: 18, color: const Color(0xFFE74C3C), onTap: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return r == true;
}

typedef RankEntry = ({String name, String avatar, Color color, bool isYou});

/// Winner screen with confetti. Returns 'again' or 'home'.
Future<String?> showWinnerDialog(BuildContext context, List<RankEntry> ranking, {bool canPlayAgain = true}) {
  const medals = ['🥇', '🥈', '🥉', '4'];
  final w = ranking.first;
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'winner',
    barrierColor: Colors.black.withValues(alpha: 0.7),
    transitionDuration: const Duration(milliseconds: 400),
    pageBuilder: (ctx, _, __) => Stack(
      children: [
        const Positioned.fill(child: Fireworks(loop: true, area: Rect.fromLTRB(0.1, 0.06, 0.9, 0.4), scale: 0.9)),
        const Positioned.fill(child: Confetti()),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Material(
                type: MaterialType.transparency,
                child: GamePanel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🏆', style: TextStyle(fontSize: 64)),
                      OutlinedTitle(w.isYou ? 'YOU WIN!' : '${w.name.toUpperCase()} WINS!', size: 30),
                      const SizedBox(height: 16),
                      for (var i = 0; i < ranking.length; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: i == 0 ? kGold.withValues(alpha: 0.25) : Colors.black.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 34,
                                child: Text(
                                  medals[i],
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white70),
                                ),
                              ),
                              AvatarBadge(avatar: ranking[i].avatar, color: ranking[i].color, size: 38),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  ranking[i].isYou ? '${ranking[i].name} (You)' : ranking[i].name,
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 18),
                      if (canPlayAgain) ...[
                        GlossyButton(label: 'PLAY AGAIN', height: 54, fontSize: 18, onTap: () => Navigator.pop(ctx, 'again')),
                        const SizedBox(height: 10),
                      ],
                      GlossyButton(label: 'HOME', height: 54, fontSize: 18, color: const Color(0xFF3498DB), onTap: () => Navigator.pop(ctx, 'home')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
    transitionBuilder: (ctx, a, _, child) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
      child: child,
    ),
  );
}

Future<void> showSettingsDialog(BuildContext context) {
  return showGameDialog(
    context,
    title: 'SETTINGS',
    child: ListenableBuilder(
      listenable: AppSettings.I,
      builder: (ctx, _) {
        final s = AppSettings.I;
        Widget row(String emoji, String label, bool v, ValueChanged<bool> f) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
              Switch(
                value: v,
                activeThumbColor: kGold,
                onChanged: (x) {
                  f(x);
                  Sfx.play(Snd.click);
                },
              ),
            ],
          ),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row('🔊', 'Sound', s.sound, (v) => s.update(sound: v)),
            row('🎵', 'Music', s.music, (v) => s.update(music: v)),
            row('📳', 'Vibration', s.vibration, (v) => s.update(vibration: v)),
            // Ad privacy choices: only shown where the law requires it (EU/UK).
            FutureBuilder<bool>(
              future: Ads.privacyOptionsRequired(),
              builder: (_, snap) => snap.data == true
                  ? TextButton.icon(
                      onPressed: Ads.showPrivacyOptions,
                      icon: const Icon(Icons.privacy_tip_outlined, color: Colors.white70),
                      label: const Text(
                        'Privacy options',
                        style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 12),
            GlossyButton(label: 'DONE', height: 52, fontSize: 18, onTap: () => Navigator.pop(ctx)),
          ],
        );
      },
    ),
  );
}

Future<void> showProfileDialog(BuildContext context) {
  final name = TextEditingController(text: AppSettings.I.name);
  var avatar = AppSettings.I.avatar;
  return showGameDialog(
    context,
    title: 'PROFILE',
    child: StatefulBuilder(
      builder: (ctx, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AvatarBadge(avatar: avatar, size: 80),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            maxLength: 16,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Your name',
              counterText: '',
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final a in kAvatars)
                GestureDetector(
                  onTap: () {
                    Sfx.play(Snd.click);
                    setState(() => avatar = a);
                  },
                  child: Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: a == avatar ? kGold : Colors.black26, borderRadius: BorderRadius.circular(12)),
                    child: Text(a, style: const TextStyle(fontSize: 26)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          GlossyButton(
            label: 'SAVE',
            height: 52,
            fontSize: 18,
            onTap: () {
              AppSettings.I.update(name: name.text.trim(), avatar: avatar);
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    ),
  );
}
