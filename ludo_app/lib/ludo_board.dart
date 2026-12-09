import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Board geometry (15x15 grid) and the painter that draws board + tokens.

const kColorValues = <String, Color>{'red': Color(0xFFED1C24), 'green': Color(0xFF00A651), 'yellow': Color(0xFFFFDE17), 'blue': Color(0xFF25AAF5)};

/// Corner yard colours (yellow's yard is a deeper gold so the bright yellow pads stand out).
const _kYard = <String, Color>{'red': Color(0xFFED1C24), 'green': Color(0xFF00A651), 'yellow': Color(0xFFCCAD08), 'blue': Color(0xFF25AAF5)};
const _kRing = Color(0xFF8E2A2A);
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

/// A silver map-pin token with a coloured ball in its head. [tip] is where the pin
/// touches the board; [u] is the size unit (one board square at full size).
void drawPin(Canvas canvas, Offset tip, double u, Color color, {Offset? shadowTip}) {
  final head = tip.translate(0, -u * 0.86);
  final R = u * 0.48;
  final d = (head - tip).distance;
  final theta = math.asin(R / d);
  final len = math.sqrt(d * d - R * R);
  Offset side(double sign) {
    final a = -math.pi / 2 + sign * theta;
    return tip + Offset(math.cos(a), math.sin(a)) * len;
  }

  Path pinPath(Offset tp) {
    final shift = tp - tip;
    final l = side(-1) + shift, r = side(1) + shift;
    return Path.combine(
      PathOperation.union,
      Path()..addOval(Rect.fromCircle(center: head + shift, radius: R)),
      Path()
        ..moveTo(tp.dx, tp.dy)
        ..lineTo(l.dx, l.dy)
        ..lineTo(r.dx, r.dy)
        ..close(),
    );
  }

  // Soft drop shadow, cast down-right.
  final st = (shadowTip ?? tip).translate(u * 0.07, u * 0.05);
  canvas.drawPath(
    pinPath(st),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.38)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, u * 0.06),
  );

  final pin = pinPath(tip);
  final box = Rect.fromLTRB(head.dx - R, head.dy - R, head.dx + R, tip.dy);
  canvas.drawPath(
    pin,
    Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFA9AEB4), Color(0xFFF4F5F7), Colors.white, Color(0xFFD9DCE0), Color(0xFF8E949B)],
        stops: [0, .28, .45, .72, 1],
      ).createShader(box),
  );
  // Light from above: darken the lower point a little.
  canvas.drawPath(
    pin,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white.withValues(alpha: 0.0), Colors.black.withValues(alpha: 0.18)],
      ).createShader(box),
  );
  canvas.drawPath(
    pin,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.035
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF5F646A),
  );

  // Socket + coloured ball.
  final br = u * 0.31;
  canvas.drawCircle(head, br * 1.13, Paint()..color = const Color(0xFF7D8288));
  final dark = Color.lerp(color, Colors.black, 0.5)!;
  final light = Color.lerp(color, Colors.white, 0.45)!;
  canvas.drawCircle(
    head,
    br,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.4),
        radius: 1.0,
        colors: [light, color, dark],
        stops: const [0, .5, 1],
      ).createShader(Rect.fromCircle(center: head, radius: br)),
  );
  canvas.drawCircle(
    head,
    br,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.03
      ..color = Color.lerp(color, Colors.black, 0.65)!,
  );
  canvas.drawOval(
    Rect.fromCenter(center: head.translate(-br * 0.32, -br * 0.42), width: br * 0.75, height: br * 0.42),
    Paint()..color = Colors.white.withValues(alpha: 0.7),
  );
}

enum BoardLayer { all, board, tokens }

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
    this.layer = BoardLayer.all,
  }) : super(repaint: pulse);

  /// Which part to paint: pins stand taller than their square, so the table
  /// paints them on an unclipped layer above the (clipped) board.
  final BoardLayer layer;

  final Map<String, List<int>> tokens;
  final List<String> active;
  final Set<String> movable; // "color:idx"
  final String? current;
  final Map<String, String> names;
  final Animation<double> pulse;

  /// Filled in on every paint, used for tap detection.
  final List<TokenHit> hits = [];

  static const _grid = Color(0xFF8C8C8C);
  static const _ink = Color(0xFF4A4A4A);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 15;
    final t = pulse.value * 2 * math.pi;
    if (layer == BoardLayer.tokens) {
      _paintTokens(canvas, c, t);
      return;
    }
    Rect cell(Offset o) => Rect.fromLTWH(o.dx * c, o.dy * c, c, c);
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = _grid
      ..strokeWidth = math.max(1, c * 0.025);

    canvas.drawRect(Offset.zero & size, fill..color = Colors.white);

    // Corner yards: flat colour, white court, ringed pads.
    for (final col in kAllColors) {
      final b = _kBase[col]!;
      final yard = _kYard[col]!;
      final outer = Rect.fromLTWH(b.dx * c, b.dy * c, 6 * c, 6 * c);
      canvas.drawRect(outer, fill..color = yard);
      final court = Rect.fromLTWH((b.dx + 1) * c, (b.dy + 1) * c, 4 * c, 4 * c);
      canvas.drawRect(court, fill..color = Colors.white);
      canvas.drawRect(
        court,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.03
          ..color = Color.lerp(yard, Colors.black, 0.3)!,
      );
      final pad = kColorValues[col]!;
      for (final s in _kSpots) {
        final p = (b + s) * c;
        canvas.drawCircle(p, c * 0.53, fill..color = pad);
        canvas.drawCircle(
          p,
          c * 0.53,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = c * 0.03
            ..color = Color.lerp(pad, Colors.black, 0.35)!,
        );
      }
      final name = names[col];
      if (name != null) {
        _text(canvas, name, Offset((b.dx + 3) * c, (b.dy + 0.5) * c), c * 0.5, Colors.white, maxWidth: 5.6 * c);
      }
      if (!active.contains(col)) {
        canvas.drawRect(outer, fill..color = Colors.white.withValues(alpha: 0.55));
      } else if (col == current) {
        // Whose turn: the white court's edge pulses.
        final w = 0.5 + 0.5 * math.sin(t);
        canvas.drawRect(
          court.inflate(c * 0.1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = c * (0.1 + 0.08 * w)
            ..color = Colors.white.withValues(alpha: 0.55 + 0.45 * w),
        );
      }
    }

    // Track: white squares, the four start squares in colour, outlined safe stars.
    for (var i = 0; i < 52; i++) {
      final r = cell(kTrack[i]);
      final startOf = _kStart.entries.where((e) => e.value == i).map((e) => e.key).firstOrNull;
      canvas.drawRect(r, fill..color = startOf != null ? kColorValues[startOf]! : Colors.white);
      canvas.drawRect(r, line);
      if (startOf == null && _kSafe.contains(i)) _outlineStar(canvas, r.center, c * 0.44, c);
    }
    // Home columns
    for (final col in kAllColors) {
      for (final o in _kHomeCol[col]!) {
        canvas.drawRect(cell(o), fill..color = kColorValues[col]!);
        canvas.drawRect(cell(o), line);
      }
    }
    // Thin arrows on the square where each colour turns into its home column.
    const entry = {
      'red': (Offset(0, 7), 0.0),
      'green': (Offset(7, 0), math.pi / 2),
      'yellow': (Offset(14, 7), math.pi),
      'blue': (Offset(7, 14), -math.pi / 2),
    };
    entry.forEach((col, e) => _arrow(canvas, cell(e.$1).center, c * 0.3, e.$2, Color.lerp(kColorValues[col]!, Colors.black, 0.05)!));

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
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.025
          ..color = _ink.withValues(alpha: 0.6),
      );
    });
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = c * 0.05
        ..color = const Color(0xFF6E6E6E),
    );

    if (layer == BoardLayer.all) _paintTokens(canvas, c, t);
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
    final draws = <({String color, int idx, Offset spot, double u, bool movable, bool ring})>[];
    for (final g in groups.values) {
      final n = g.length;
      final isHome = list[g.first].pos == 56;
      final scale = isHome ? 0.55 : (n == 1 ? 1.0 : (n == 2 ? 0.8 : 0.68));
      final spread = isHome ? 0.18 : 0.22;
      for (var k = 0; k < n; k++) {
        final e = list[g[k]];
        var p = e.p;
        if (n > 1) {
          final a = k / n * 2 * math.pi + math.pi;
          p += Offset(math.cos(a), math.sin(a) * 0.6) * spread;
        }
        draws.add((color: e.color, idx: e.idx, spot: p * c, u: c * scale, movable: movable.contains('${e.color}:${e.idx}'), ring: !isHome && k == 0));
      }
    }
    // Rings first (under every pin), then pins from back (top) to front (bottom).
    for (final d in draws) {
      if (!d.ring) continue;
      canvas.drawCircle(
        d.spot,
        c * 0.36,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.075
          ..color = _kRing,
      );
    }
    draws.sort((a, b) {
      if (a.movable != b.movable) return a.movable ? 1 : -1;
      return a.spot.dy.compareTo(b.spot.dy);
    });
    for (final d in draws) {
      final u = d.u;
      var tip = d.spot.translate(0, u * 0.1);
      if (d.movable) {
        // Spinning dashed ring around the spot, and the pin hops.
        final ringR = c * (0.5 + 0.04 * math.sin(t * 2));
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.07
          ..strokeCap = StrokeCap.round;
        final rect = Rect.fromCircle(center: d.spot, radius: ringR);
        for (var k = 0; k < 8; k++) {
          final a = t / 2 + k * math.pi / 4;
          canvas.drawArc(rect, a, math.pi / 6, false, ring..color = Colors.black.withValues(alpha: 0.6));
          canvas.drawArc(rect.deflate(c * 0.02), a, math.pi / 6, false, ring..color = Colors.white);
        }
        tip = tip.translate(0, -c * 0.2 * math.sin(t).abs());
      }
      drawPin(canvas, tip, u, kColorValues[d.color]!, shadowTip: d.spot.translate(0, u * 0.1));
      // Tap target: the pin's body (a bit above the spot).
      hits.add(TokenHit(d.color, d.idx, d.spot.translate(0, -u * 0.4), u * 0.55, d.movable));
    }
  }

  void _arrow(Canvas canvas, Offset center, double r, double angle, Color color) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(Offset(-r, 0), Offset(r, 0), p);
    canvas.drawPath(
      Path()
        ..moveTo(r * 0.45, -r * 0.45)
        ..lineTo(r, 0)
        ..lineTo(r * 0.45, r * 0.45),
      p,
    );
    canvas.restore();
  }

  Path _starPath(Offset center, double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * 0.42;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = center + Offset(math.cos(a), math.sin(a)) * rad;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  void _outlineStar(Canvas canvas, Offset center, double r, double c) {
    final path = _starPath(center.translate(0, r * 0.06), r);
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = c * 0.035
        ..strokeJoin = StrokeJoin.round
        ..color = _ink,
    );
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
