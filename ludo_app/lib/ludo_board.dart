import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Board geometry (15x15 grid) and the painter that draws board + tokens.

const kColorValues = <String, Color>{
  'red': Color(0xFFE53935),
  'green': Color(0xFF2E9E4F),
  'yellow': Color(0xFFF6C90E),
  'blue': Color(0xFF1E88E5),
};
const _kLight = <String, Color>{
  'red': Color(0xFFFFCDD2),
  'green': Color(0xFFC8E6C9),
  'yellow': Color(0xFFFFF3B0),
  'blue': Color(0xFFBBDEFB),
};
const kAllColors = ['red', 'green', 'yellow', 'blue'];

Color playerColor(String? c) => kColorValues[c] ?? Colors.grey;

const _kStart = {'red': 0, 'green': 13, 'yellow': 26, 'blue': 39};
const _kSafe = {0, 8, 13, 21, 26, 34, 39, 47};

/// The 52 shared squares, clockwise, starting at red's start square.
final List<Offset> kTrack = () {
  final t = <Offset>[];
  // Runs of squares: (startX, startY, dx, dy, count)
  const runs = [
    [1, 6, 1, 0, 5], [6, 5, 0, -1, 6], [7, 0, 0, 0, 1], [8, 0, 0, 1, 6],
    [9, 6, 1, 0, 6], [14, 7, 0, 0, 1], [14, 8, -1, 0, 6], [8, 9, 0, 1, 6],
    [7, 14, 0, 0, 1], [6, 14, 0, -1, 6], [5, 8, -1, 0, 6], [0, 7, 0, 0, 1], [0, 6, 0, 0, 1],
  ];
  for (final r in runs) {
    for (var i = 0; i < r[4]; i++) {
      t.add(Offset((r[0] + r[2] * i).toDouble(), (r[1] + r[3] * i).toDouble()));
    }
  }
  return t;
}();

final Map<String, List<Offset>> _kHomeCol = {
  'red': [for (var x = 1; x <= 5; x++) Offset(x.toDouble(), 7)],
  'green': [for (var y = 1; y <= 5; y++) Offset(7, y.toDouble())],
  'yellow': [for (var x = 13; x >= 9; x--) Offset(x.toDouble(), 7)],
  'blue': [for (var y = 13; y >= 9; y--) Offset(7, y.toDouble())],
};
const _kBase = {'red': Offset(0, 0), 'green': Offset(9, 0), 'yellow': Offset(9, 9), 'blue': Offset(0, 9)};
const _kSpots = [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)];
const _kCenter = {
  'red': Offset(6.5, 7.5),
  'green': Offset(7.5, 6.5),
  'yellow': Offset(8.5, 7.5),
  'blue': Offset(7.5, 8.5),
};

/// Centre of a token, in cell units.
Offset tokenPoint(String color, int idx, int pos) {
  if (pos == -1) return _kBase[color]! + _kSpots[idx];
  if (pos <= 50) return kTrack[(_kStart[color]! + pos) % 52] + const Offset(0.5, 0.5);
  if (pos < 56) return _kHomeCol[color]![pos - 51] + const Offset(0.5, 0.5);
  return _kCenter[color]!;
}

/// A glossy game pawn standing on [center]; [r] is roughly its radius.
void drawPawn(Canvas canvas, Offset center, double r, Color base, {Offset? shadowAt}) {
  final dark = Color.lerp(base, Colors.black, 0.45)!;
  final light = Color.lerp(base, Colors.white, 0.45)!;
  final s = shadowAt ?? center;
  canvas.drawOval(Rect.fromCenter(center: s.translate(0, r * 0.62), width: r * 1.9, height: r * 0.7),
      Paint()..color = Colors.black.withValues(alpha: 0.28));
  final cx = center.dx, cy = center.dy;
  final body = Path()
    ..moveTo(cx - r * 0.85, cy + r * 0.62)
    ..quadraticBezierTo(cx - r * 0.85, cy + r * 0.15, cx - r * 0.32, cy - r * 0.05)
    ..lineTo(cx + r * 0.32, cy - r * 0.05)
    ..quadraticBezierTo(cx + r * 0.85, cy + r * 0.15, cx + r * 0.85, cy + r * 0.62)
    ..quadraticBezierTo(cx, cy + r * 0.9, cx - r * 0.85, cy + r * 0.62)
    ..close();
  final bodyRect = Rect.fromLTRB(cx - r, cy - r * 0.1, cx + r, cy + r * 0.9);
  canvas.drawPath(body, Paint()..shader = LinearGradient(colors: [light, base, dark], stops: const [0, .45, 1]).createShader(bodyRect));
  canvas.drawPath(body, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.1
    ..color = dark);
  final head = Offset(cx, cy - r * 0.42);
  final hr = r * 0.56;
  canvas.drawCircle(
      head,
      hr,
      Paint()
        ..shader = RadialGradient(center: const Alignment(-0.4, -0.5), colors: [Colors.white, light, base, dark], stops: const [0, .2, .65, 1])
            .createShader(Rect.fromCircle(center: head, radius: hr)));
  canvas.drawCircle(head, hr, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.1
    ..color = dark);
}

class TokenHit {
  TokenHit(this.color, this.idx, this.center, this.radius, this.movable);
  final String color;
  final int idx;
  final Offset center;
  final double radius;
  final bool movable;
}

class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.tokens,
    required this.active,
    required this.movable,
    required this.current,
    required this.names,
    required this.pulse,
  }) : super(repaint: pulse);

  final Map<String, List<int>> tokens;
  final List<String> active;
  final Set<String> movable; // "color:idx"
  final String? current;
  final Map<String, String> names;
  final Animation<double> pulse;

  /// Filled in on every paint, used for tap detection.
  final List<TokenHit> hits = [];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 15;
    final t = pulse.value * 2 * math.pi;
    Rect cell(Offset o) => Rect.fromLTWH(o.dx * c, o.dy * c, c, c);
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFB0BEC5)
      ..strokeWidth = math.max(1, c * 0.04);

    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(c * 0.4)), fill..color = Colors.white);

    // Bases
    for (final col in kAllColors) {
      final b = _kBase[col]!;
      final outer = Rect.fromLTWH(b.dx * c, b.dy * c, 6 * c, 6 * c);
      canvas.drawRect(outer, fill..color = kColorValues[col]!);
      final inner = Rect.fromLTWH((b.dx + 1) * c, (b.dy + 1) * c, 4 * c, 4 * c);
      canvas.drawRRect(RRect.fromRectAndRadius(inner, Radius.circular(c * 0.5)), fill..color = Colors.white);
      for (final s in _kSpots) {
        final p = (b + s) * c;
        canvas.drawCircle(p, c * 0.62, fill..color = _kLight[col]!);
        canvas.drawCircle(
            p,
            c * 0.62,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = c * 0.06
              ..color = kColorValues[col]!);
      }
      final name = names[col];
      if (name != null) {
        _text(canvas, name, Offset((b.dx + 3) * c, (b.dy + 0.5) * c), c * 0.5, Colors.white, maxWidth: 5.6 * c);
      }
      if (!active.contains(col)) {
        canvas.drawRect(outer, fill..color = Colors.white.withValues(alpha: 0.6));
      } else if (col == current) {
        final glow = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * (0.18 + 0.08 * math.sin(t))
          ..color = Colors.white.withValues(alpha: 0.9);
        canvas.drawRect(outer.deflate(c * 0.15), glow);
      }
    }

    // Track
    for (var i = 0; i < 52; i++) {
      final r = cell(kTrack[i]);
      final startOf = _kStart.entries.where((e) => e.value == i).map((e) => e.key).firstOrNull;
      canvas.drawRect(r, fill..color = startOf != null ? kColorValues[startOf]! : Colors.white);
      canvas.drawRect(r, line);
      if (_kSafe.contains(i)) {
        _star(canvas, r.center, c * 0.32, startOf != null ? Colors.white : const Color(0xFF90A4AE));
      }
    }
    // Home columns
    for (final col in kAllColors) {
      for (final o in _kHomeCol[col]!) {
        canvas.drawRect(cell(o), fill..color = kColorValues[col]!);
        canvas.drawRect(cell(o), line);
      }
    }
    // Arrows on the square where each colour turns into its home column.
    const entry = {
      'red': (Offset(0, 7), 0.0),
      'green': (Offset(7, 0), math.pi / 2),
      'yellow': (Offset(14, 7), math.pi),
      'blue': (Offset(7, 14), -math.pi / 2),
    };
    entry.forEach((col, e) => _arrow(canvas, cell(e.$1).center, c * 0.34, e.$2, kColorValues[col]!));
    // Centre triangles
    Offset pt(double x, double y) => Offset(x * c, y * c);
    final mid = pt(7.5, 7.5);
    final tri = {
      'red': [pt(6, 6), pt(6, 9)],
      'green': [pt(6, 6), pt(9, 6)],
      'yellow': [pt(9, 6), pt(9, 9)],
      'blue': [pt(6, 9), pt(9, 9)],
    };
    tri.forEach((col, v) {
      final path = Path()
        ..moveTo(v[0].dx, v[0].dy)
        ..lineTo(v[1].dx, v[1].dy)
        ..lineTo(mid.dx, mid.dy)
        ..close();
      canvas.drawPath(path, fill..color = kColorValues[col]!);
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white
        ..strokeWidth = c * 0.05);
    });
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.08
          ..color = const Color(0xFF37474F));

    _paintTokens(canvas, c, t);
  }

  void _paintTokens(Canvas canvas, double c, double t) {
    hits.clear();
    final list = <({String color, int idx, int pos, Offset p})>[];
    tokens.forEach((col, arr) {
      for (var i = 0; i < arr.length; i++) {
        list.add((color: col, idx: i, pos: arr[i], p: tokenPoint(col, i, arr[i])));
      }
    });
    // Group tokens that share a square so they can be fanned out.
    final groups = <String, List<int>>{};
    for (var i = 0; i < list.length; i++) {
      final e = list[i];
      final key = e.pos == -1 ? '${e.color}b${e.idx}' : (e.pos == 56 ? 'home-${e.color}' : '${e.p.dx},${e.p.dy}');
      groups.putIfAbsent(key, () => []).add(i);
    }
    final draws = <({String color, int idx, Offset center, double r, bool movable})>[];
    for (final g in groups.values) {
      final n = g.length;
      final isHome = list[g.first].pos == 56;
      final scale = isHome ? 0.5 : (n == 1 ? 1.0 : (n == 2 ? 0.78 : 0.66));
      final spread = isHome ? 0.16 : 0.2;
      for (var k = 0; k < n; k++) {
        final e = list[g[k]];
        var p = e.p;
        if (n > 1) {
          final a = k / n * 2 * math.pi - math.pi / 4;
          p += Offset(math.cos(a), math.sin(a)) * spread;
        }
        draws.add((
          color: e.color,
          idx: e.idx,
          center: p * c,
          r: c * 0.38 * scale,
          movable: movable.contains('${e.color}:${e.idx}'),
        ));
      }
    }
    draws.sort((a, b) => (a.movable ? 1 : 0) - (b.movable ? 1 : 0));
    for (final d in draws) {
      var center = d.center;
      final r = d.r;
      if (d.movable) {
        center = center.translate(0, -c * 0.12 * math.sin(t).abs());
        canvas.drawCircle(
            d.center,
            r * (1.3 + 0.1 * math.sin(t * 2)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = c * 0.08
              ..color = const Color(0xFF111111));
      }
      drawPawn(canvas, center, r, kColorValues[d.color]!, shadowAt: d.center);
      hits.add(TokenHit(d.color, d.idx, d.center, r, d.movable));
    }
  }

  void _arrow(Canvas canvas, Offset center, double r, double angle, Color color) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.28
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(Offset(-r, 0), Offset(r, 0), p);
    canvas.drawPath(
        Path()
          ..moveTo(r * 0.3, -r * 0.6)
          ..lineTo(r, 0)
          ..lineTo(r * 0.3, r * 0.6),
        p);
    canvas.restore();
  }

  void _star(Canvas canvas, Offset center, double r, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = center + Offset(math.cos(a), math.sin(a)) * rad;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color, {required double maxWidth}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              color: color,
              fontSize: size,
              fontWeight: FontWeight.w700,
              shadows: const [Shadow(blurRadius: 3, color: Colors.black54)])),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant BoardPainter old) => true;
}
