import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Board geometry (15x15 grid) and the painter that draws board + tokens.

const kColorValues = <String, Color>{'red': Color(0xFFE53935), 'green': Color(0xFF2E9E4F), 'yellow': Color(0xFFF6C90E), 'blue': Color(0xFF1E88E5)};
const kAllColors = ['red', 'green', 'yellow', 'blue'];

Color playerColor(String? c) => kColorValues[c] ?? Colors.grey;

const _kStart = {'red': 0, 'green': 13, 'yellow': 26, 'blue': 39};
const _kSafe = {0, 8, 13, 21, 26, 34, 39, 47};

/// The 52 shared squares, clockwise, starting at red's start square.
final List<Offset> kTrack = () {
  final t = <Offset>[];
  // Runs of squares: (startX, startY, dx, dy, count)
  const runs = [
    [1, 6, 1, 0, 5],
    [6, 5, 0, -1, 6],
    [7, 0, 0, 0, 1],
    [8, 0, 0, 1, 6],
    [9, 6, 1, 0, 6],
    [14, 7, 0, 0, 1],
    [14, 8, -1, 0, 6],
    [8, 9, 0, 1, 6],
    [7, 14, 0, 0, 1],
    [6, 14, 0, -1, 6],
    [5, 8, -1, 0, 6],
    [0, 7, 0, 0, 1],
    [0, 6, 0, 0, 1],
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
const _kCenter = {'red': Offset(6.5, 7.5), 'green': Offset(7.5, 6.5), 'yellow': Offset(8.5, 7.5), 'blue': Offset(7.5, 8.5)};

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
  canvas.drawOval(
    Rect.fromCenter(center: s.translate(r * 0.08, r * 0.72), width: r * 2.1, height: r * 0.7),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.12),
  );
  final cx = center.dx, cy = center.dy;
  final deep = Color.lerp(base, Colors.black, 0.62)!;

  // Parts: round plinth, flared body, collar ring, glossy head.
  final plinthTop = Rect.fromCenter(center: Offset(cx, cy + r * 0.46), width: r * 1.75, height: r * 0.52);
  final plinthBot = plinthTop.shift(Offset(0, r * 0.2));
  final plinth = Path.combine(
    PathOperation.union,
    Path.combine(
      PathOperation.union,
      Path()..addOval(plinthBot),
      Path()..addRect(Rect.fromLTRB(plinthTop.left, plinthTop.center.dy, plinthTop.right, plinthBot.center.dy)),
    ),
    Path()..addOval(plinthTop),
  );
  final body = Path()
    ..moveTo(cx - r * 0.25, cy - r * 0.12)
    ..cubicTo(cx - r * 0.27, cy + r * 0.18, cx - r * 0.58, cy + r * 0.34, cx - r * 0.74, cy + r * 0.48)
    ..lineTo(cx + r * 0.74, cy + r * 0.48)
    ..cubicTo(cx + r * 0.58, cy + r * 0.34, cx + r * 0.27, cy + r * 0.18, cx + r * 0.25, cy - r * 0.12)
    ..close();
  final collar = Rect.fromCenter(center: Offset(cx, cy - r * 0.1), width: r * 0.98, height: r * 0.3);
  final head = Offset(cx, cy - r * 0.5);
  final hr = r * 0.45;

  // White outline so a pawn stays visible on any square, even its own colour.
  final rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.26
    ..strokeJoin = StrokeJoin.round
    ..color = Colors.white;
  canvas.drawPath(plinth, rim);
  canvas.drawPath(body, rim);
  canvas.drawOval(collar, rim);
  canvas.drawCircle(head, hr, rim);

  final edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.06
    ..color = deep.withValues(alpha: 0.7);
  // Cylinder shading: lit from the upper left.
  Shader cyl(Rect rc, List<Color> cols) => LinearGradient(colors: cols, stops: const [0, .22, .42, .72, 1]).createShader(rc);
  final wide = Rect.fromLTRB(cx - r * 0.9, cy - r, cx + r * 0.9, cy + r);

  canvas.drawPath(plinth, Paint()..shader = cyl(wide, [deep, dark, base, dark, deep]));
  canvas.drawPath(plinth, edge);
  canvas.drawOval(plinthTop, Paint()..shader = cyl(wide, [dark, base, light, base, dark]));
  canvas.drawOval(plinthTop, edge);

  canvas.drawPath(body, Paint()..shader = cyl(wide, [dark, base, light, base, deep]));
  canvas.drawPath(body, edge);
  // Glossy streak down the body.
  canvas.drawPath(
    Path()
      ..moveTo(cx - r * 0.16, cy - r * 0.02)
      ..quadraticBezierTo(cx - r * 0.24, cy + r * 0.24, cx - r * 0.48, cy + r * 0.42),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.09
      ..color = Colors.white.withValues(alpha: 0.45),
  );

  canvas.drawOval(collar, Paint()..shader = cyl(wide, [dark, light, Colors.white, base, dark]));
  canvas.drawOval(collar, edge);

  canvas.drawCircle(
    head,
    hr,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.45),
        radius: 0.95,
        colors: [Colors.white, light, base, dark, deep],
        stops: const [0, .16, .5, .85, 1],
      ).createShader(Rect.fromCircle(center: head, radius: hr)),
  );
  canvas.drawCircle(head, hr, edge);
  // Specular spark on the head.
  canvas.drawOval(
    Rect.fromCenter(center: head.translate(-hr * 0.35, -hr * 0.42), width: hr * 0.55, height: hr * 0.34),
    Paint()..color = Colors.white.withValues(alpha: 0.85),
  );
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
  BoardPainter({required this.tokens, required this.active, required this.movable, required this.current, required this.names, required this.pulse})
    : super(repaint: pulse);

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
      ..color = const Color(0xFFC3C9D6)
      ..strokeWidth = math.max(1, c * 0.035);
    const tl = Alignment.topLeft, br = Alignment.bottomRight;

    canvas.drawRect(Offset.zero & size, fill..color = const Color(0xFFF7F8FC));

    // Bases: glossy colour yard, white inner court, raised token pads.
    for (final col in kAllColors) {
      final b = _kBase[col]!;
      final base = kColorValues[col]!;
      final dark = Color.lerp(base, Colors.black, 0.28)!;
      final light = Color.lerp(base, Colors.white, 0.22)!;
      final outer = Rect.fromLTWH(b.dx * c, b.dy * c, 6 * c, 6 * c);
      canvas.drawRect(outer, Paint()..shader = LinearGradient(begin: tl, end: br, colors: [light, base, dark]).createShader(outer));
      // soft diagonal sheen stripes
      canvas.save();
      canvas.clipRect(outer);
      final stripe = Paint()
        ..color = Colors.white.withValues(alpha: 0.07)
        ..strokeWidth = c * 0.45;
      for (var k = -6; k < 7; k++) {
        final x = outer.left + k * c * 1.1;
        canvas.drawLine(Offset(x, outer.bottom), Offset(x + 6 * c, outer.top), stripe);
      }
      canvas.restore();

      final court = RRect.fromRectAndRadius(Rect.fromLTWH((b.dx + 0.8) * c, (b.dy + 0.8) * c, 4.4 * c, 4.4 * c), Radius.circular(c * 0.8));
      canvas.drawRRect(court.shift(Offset(0, c * 0.12)), fill..color = dark.withValues(alpha: 0.55));
      canvas.drawRRect(
        court,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFEDEFF5)],
          ).createShader(court.outerRect),
      );
      for (final s in _kSpots) {
        final p = (b + s) * c;
        canvas.drawCircle(p.translate(0, c * 0.07), c * 0.66, fill..color = dark.withValues(alpha: 0.45));
        canvas.drawCircle(
          p,
          c * 0.66,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.3, -0.4),
              colors: [light, base, dark],
              stops: const [0, .6, 1],
            ).createShader(Rect.fromCircle(center: p, radius: c * 0.66)),
        );
        canvas.drawCircle(p, c * 0.47, fill..color = Color.lerp(base, Colors.white, 0.78)!);
        canvas.drawCircle(
          p,
          c * 0.47,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = c * 0.06
            ..color = dark.withValues(alpha: 0.35),
        );
      }
      final name = names[col];
      if (name != null) {
        _text(canvas, name, Offset((b.dx + 3) * c, (b.dy + 0.4) * c), c * 0.5, Colors.white, maxWidth: 5.6 * c);
      }
      if (!active.contains(col)) {
        canvas.drawRect(outer, fill..color = Colors.white.withValues(alpha: 0.5));
      } else if (col == current) {
        final w = 0.5 + 0.5 * math.sin(t);
        final glowRect = RRect.fromRectAndRadius(outer.deflate(c * 0.2), Radius.circular(c * 0.3));
        canvas.drawRRect(
          glowRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = c * 0.3
            ..color = Colors.white.withValues(alpha: 0.25 + 0.3 * w)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, c * 0.18),
        );
        canvas.drawRRect(
          glowRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = c * (0.08 + 0.04 * w)
            ..color = Colors.white.withValues(alpha: 0.75 + 0.25 * w),
        );
      }
    }

    // Track
    for (var i = 0; i < 52; i++) {
      final r = cell(kTrack[i]);
      final startOf = _kStart.entries.where((e) => e.value == i).map((e) => e.key).firstOrNull;
      if (startOf != null) {
        final base = kColorValues[startOf]!;
        canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: tl,
              end: br,
              colors: [Color.lerp(base, Colors.white, 0.2)!, Color.lerp(base, Colors.black, 0.15)!],
            ).createShader(r),
        );
      } else {
        canvas.drawRect(r, Paint()..shader = const LinearGradient(begin: tl, end: br, colors: [Colors.white, Color(0xFFEEF0F6)]).createShader(r));
      }
      canvas.drawRect(r, line);
      if (_kSafe.contains(i)) {
        if (startOf == null) canvas.drawCircle(r.center, c * 0.4, fill..color = const Color(0xFFE2E6EF));
        _star(canvas, r.center, c * 0.32, startOf != null ? Colors.white : const Color(0xFF8C98AE));
      }
    }
    // Home columns
    for (final col in kAllColors) {
      final base = kColorValues[col]!;
      for (final o in _kHomeCol[col]!) {
        final r = cell(o);
        canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: tl,
              end: br,
              colors: [Color.lerp(base, Colors.white, 0.25)!, Color.lerp(base, Colors.black, 0.12)!],
            ).createShader(r),
        );
        canvas.drawRect(r, line);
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
      final base = kColorValues[col]!;
      final edge = Offset((v[0].dx + v[1].dx) / 2, (v[0].dy + v[1].dy) / 2);
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment((edge.dx - mid.dx) / (1.5 * c), (edge.dy - mid.dy) / (1.5 * c)),
            end: Alignment.center,
            colors: [Color.lerp(base, Colors.black, 0.15)!, Color.lerp(base, Colors.white, 0.3)!],
          ).createShader(Rect.fromCenter(center: mid, width: 3 * c, height: 3 * c)),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white
          ..strokeWidth = c * 0.06,
      );
    });
    // Gold medallion in the very centre.
    canvas.drawCircle(mid.translate(0, c * 0.05), c * 0.36, fill..color = Colors.black26);
    canvas.drawCircle(
      mid,
      c * 0.34,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFFFFF4C2), Color(0xFFFFC93C), Color(0xFFC07A00)],
          stops: [0, .5, 1],
        ).createShader(Rect.fromCircle(center: mid, radius: c * 0.34)),
    );
    _star(canvas, mid, c * 0.2, Colors.white);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = c * 0.08
        ..color = const Color(0xFF3A2A12),
    );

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
          r: c * (e.pos == -1 ? 0.6 : 0.52) * scale,
          movable: movable.contains('${e.color}:${e.idx}'),
        ));
      }
    }
    draws.sort((a, b) => (a.movable ? 1 : 0) - (b.movable ? 1 : 0));
    for (final d in draws) {
      var center = d.center;
      final r = d.r;
      if (d.movable) {
        center = center.translate(0, -c * 0.16 * math.sin(t).abs());
        final ringR = r * (1.35 + 0.08 * math.sin(t * 2));
        final colr = kColorValues[d.color]!;
        canvas.drawCircle(d.center, ringR, Paint()..color = colr.withValues(alpha: 0.28));
        // Spinning dashed ring.
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.075
          ..strokeCap = StrokeCap.round;
        final rect = Rect.fromCircle(center: d.center, radius: ringR);
        for (var k = 0; k < 8; k++) {
          final a = t / 2 + k * math.pi / 4;
          canvas.drawArc(rect, a, math.pi / 6, false, ring..color = Colors.black.withValues(alpha: 0.55));
          canvas.drawArc(rect.deflate(c * 0.02), a, math.pi / 6, false, ring..color = Colors.white);
        }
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
      p,
    );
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
          shadows: const [Shadow(blurRadius: 3, color: Colors.black54)],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant BoardPainter old) => true;
}
