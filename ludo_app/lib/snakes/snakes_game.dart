import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/settings.dart';
import '../ludo/ludo_controller.dart' show Seat;
import '../ludo_board.dart';

/* ---------------- rules ---------------- */

const kLadders = {3: 22, 8: 30, 28: 55, 36: 57, 51: 72, 58: 77, 71: 92, 80: 99};
const kSnakes = {17: 4, 32: 10, 48: 26, 62: 18, 64: 43, 88: 67, 95: 56, 97: 78};

/// Square n (1..100) → centre in cell units on a 10x10 board (1 is bottom-left, rows zig-zag).
Offset cellCenter(int n) {
  final i = n - 1;
  final row = i ~/ 10;
  final col = row.isEven ? i % 10 : 9 - i % 10;
  return Offset(col + 0.5, 9 - row + 0.5);
}

typedef Slide = ({String color, int from, int to, double t, bool snake});

class SnakesController extends ChangeNotifier {
  SnakesController(this.seats) : turn = math.Random().nextInt(seats.length) {
    for (final s in seats) {
      pos[s.color] = 0;
      shown[s.color] = 0;
    }
    _later(900, _onTurnStart);
  }

  final List<Seat> seats;
  final Map<String, int> pos = {}; // real position, 0 = not on board yet
  final Map<String, int> shown = {}; // position drawn during step animation
  Slide? slide;
  int turn;
  int diceFace = 6;
  bool diceRolling = false;
  String phase = 'roll'; // roll | moving | over
  String? winner;
  String? note;
  int _sixes = 0;
  final _rng = math.Random();
  final List<Timer> _timers = [];
  bool _disposed = false;
  VoidCallback? onGameOver;

  Seat get currentSeat => seats[turn];
  String get current => currentSeat.color;
  bool get _multipleLocal => seats.where((s) => s.isLocalHuman).length > 1;
  bool get canRoll => phase == 'roll' && currentSeat.isLocalHuman && !diceRolling;

  String get statusText {
    if (phase == 'over') {
      final w = seats.firstWhere((s) => s.color == winner);
      return '🏆 ${w.isLocalHuman && !_multipleLocal ? 'You win!' : '${w.name} wins!'}';
    }
    if (note != null) return note!;
    final s = currentSeat;
    if (diceRolling) return 'Rolling…';
    if (phase == 'moving') return '${s.isLocalHuman && !_multipleLocal ? 'You' : s.name} moving…';
    if (s.isLocalHuman) return _multipleLocal ? "${s.name}'s turn — tap the dice!" : 'Your turn — tap the dice!';
    return '${s.name} is thinking…';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _later(int ms, VoidCallback f) {
    late Timer t;
    t = Timer(Duration(milliseconds: ms), () {
      _timers.remove(t);
      if (!_disposed) f();
    });
    _timers.add(t);
  }

  void roll() {
    if (canRoll) _doRoll();
  }

  void _doRoll() {
    phase = 'moving';
    note = null;
    final v = _rng.nextInt(6) + 1;
    diceRolling = true;
    Sfx.play(Snd.dice);
    var n = 0;
    late Timer t;
    t = Timer.periodic(const Duration(milliseconds: 65), (_) {
      if (_disposed) return t.cancel();
      if (++n >= 9) {
        t.cancel();
        diceFace = v;
        diceRolling = false;
        if (v == 6) Sfx.play(Snd.six);
        _afterRoll(v);
      } else {
        diceFace = _rng.nextInt(6) + 1;
      }
      _notify();
    });
    _notify();
  }

  void _afterRoll(int v) {
    final c = current;
    final from = pos[c]!;
    final target = from + v;
    if (target > 100) {
      note = 'Need exactly ${100 - from} to finish!';
      _later(1000, () => _endTurn(false));
      _notify();
      return;
    }
    var step = from;
    late Timer t;
    t = Timer.periodic(const Duration(milliseconds: 190), (_) {
      if (_disposed) return t.cancel();
      step++;
      shown[c] = step;
      Sfx.play(Snd.step);
      if (step >= target) {
        t.cancel();
        pos[c] = target;
        _later(250, () => _afterLand(c, target, v));
      }
      _notify();
    });
  }

  void _afterLand(String c, int at, int dice) {
    final ladder = kLadders[at];
    final snake = kSnakes[at];
    final dest = ladder ?? snake;
    if (dest == null) return _finishMove(c, at, dice);
    final isSnake = snake != null;
    Sfx.play(isSnake ? Snd.snake : Snd.ladder);
    if (isSnake) Sfx.haptic(true);
    note = isSnake ? '🐍 Oh no! Bitten by a snake!' : '🪜 Climbed a ladder!';
    final ms = isSnake ? 1100 : 800;
    final start = DateTime.now();
    late Timer t;
    t = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (_disposed) return t.cancel();
      final p = (DateTime.now().difference(start).inMilliseconds / ms).clamp(0.0, 1.0);
      slide = (color: c, from: at, to: dest, t: Curves.easeInOut.transform(p), snake: isSnake);
      if (p >= 1) {
        t.cancel();
        slide = null;
        pos[c] = dest;
        shown[c] = dest;
        _finishMove(c, dest, dice);
      }
      _notify();
    });
  }

  void _finishMove(String c, int at, int dice) {
    if (at == 100) {
      phase = 'over';
      winner = c;
      note = null;
      Sfx.play(Snd.win);
      final humans = seats.where((s) => s.isLocalHuman).toList();
      if (humans.length == 1 && seats.any((s) => s.isBot)) {
        AppSettings.I.recordGame(won: humans.first.color == c);
      }
      _notify();
      _later(700, () => onGameOver?.call());
      return;
    }
    _later(note != null ? 700 : 150, () => _endTurn(dice == 6));
  }

  void _endTurn(bool extra) {
    note = null;
    if (extra && _sixes < 2) {
      _sixes++;
      note = '🎲 Rolled a 6 — roll again!';
    } else {
      _sixes = 0;
      turn = (turn + 1) % seats.length;
    }
    phase = 'roll';
    _onTurnStart();
  }

  void _onTurnStart() {
    _notify();
    if (phase == 'over') return;
    if (currentSeat.isBot) {
      _later(800 + _rng.nextInt(400), _doRoll);
    } else {
      Sfx.play(Snd.turn, volume: 0.6);
    }
  }

  /// Players ordered by finish: winner first, then by how far they got.
  List<Seat> ranking() {
    final list = List<Seat>.from(seats);
    list.sort((a, b) {
      if (a.color == winner) return -1;
      if (b.color == winner) return 1;
      return pos[b.color]!.compareTo(pos[a.color]!);
    });
    return list;
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }
}

/* ---------------- board painter ---------------- */

const _kSqRed = Color(0xFFE8443A), _kSqBlue = Color(0xFF3AA6E0), _kSqGreen = Color(0xFF2EA84E), _kSqYellow = Color(0xFFFAD52F);

/// Square colours: a fixed, random-looking mix where no two neighbours match.
final List<Color> _kSquareColors = () {
  const palette = [_kSqRed, _kSqBlue, _kSqGreen, _kSqYellow, Colors.white];
  final rnd = math.Random(11);
  final grid = List<List<Color>>.generate(10, (_) => List.filled(10, Colors.white));
  for (var y = 0; y < 10; y++) {
    for (var x = 0; x < 10; x++) {
      Color pick;
      do {
        pick = palette[rnd.nextInt(palette.length)];
      } while ((x > 0 && grid[y][x - 1] == pick) || (y > 0 && grid[y - 1][x] == pick));
      grid[y][x] = pick;
    }
  }
  return [
    for (var n = 1; n <= 100; n++)
      () {
        final p = cellCenter(n);
        return (n == 1 || n == 100) ? Colors.white : grid[p.dy.floor()][p.dx.floor()];
      }(),
  ];
}();

const _kSnakeLooks = [
  (Color(0xFF7CC242), Color(0xFF3E7D1E)), // green
  (Color(0xFF3B8ED6), Color(0xFF1C4F8A)), // blue
  (Color(0xFFF3C02C), Color(0xFFC7801A)), // yellow
  (Color(0xFFE9573F), Color(0xFFF2A33A)), // red with orange spots
];

class SnakesBoardPainter extends CustomPainter {
  SnakesBoardPainter(this.game, this.pulse) : super(repaint: pulse);
  final SnakesController game;
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 10;
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, c * 0.035)
      ..color = const Color(0xFF1A1A1A);
    for (var n = 1; n <= 100; n++) {
      final r = Rect.fromCenter(center: cellCenter(n) * c, width: c, height: c);
      canvas.drawRect(r, Paint()..color = _kSquareColors[n - 1]);
      if (n == 100) {
        _crown(canvas, r.center.translate(0, -c * 0.2), c * 0.22);
        _text(canvas, 'FINISH', r.center.translate(0, c * 0.1), c * 0.17, Colors.black);
        _text(canvas, '100', r.center.translate(0, c * 0.3), c * 0.19, Colors.black);
      } else if (n == 1) {
        _text(canvas, 'START', r.center.translate(-c * 0.08, c * 0.3), c * 0.16, Colors.black);
        _startArrow(canvas, r.center.translate(c * 0.33, c * 0.3), c * 0.13);
      } else {
        _text(canvas, '$n', r.center, c * 0.36, const Color(0xFF111111));
      }
    }
    for (var n = 1; n <= 100; n++) {
      canvas.drawRect(Rect.fromCenter(center: cellCenter(n) * c, width: c, height: c), grid);
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = c * 0.07
        ..color = const Color(0xFF1A1A1A),
    );
    kLadders.forEach((a, b) => _ladder(canvas, cellCenter(a) * c, cellCenter(b) * c, c));
    var i = 0;
    kSnakes.forEach((a, b) => _snake(canvas, a, b, c, _kSnakeLooks[i++ % _kSnakeLooks.length]));
    _tokens(canvas, c);
  }

  /* ---- ladders: two wooden rails with rungs ---- */

  void _ladder(Canvas canvas, Offset a, Offset b, double c) {
    final d = b - a;
    final len = d.distance;
    final dir = d / len;
    // Run a little past both square centres, like a ladder resting on them.
    a -= dir * c * 0.25;
    b += dir * c * 0.25;
    final full = b - a;
    final perp = Offset(-dir.dy, dir.dx) * (c * 0.17);
    const wood = Color(0xFFD29A5A), woodDark = Color(0xFF7A4E25);
    Paint stroke(Color col, double w) => Paint()
      ..color = col
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    final sh = Offset(c * 0.04, c * 0.05);
    for (final s in [perp, -perp]) {
      canvas.drawLine(a + s + sh, b + s + sh, stroke(Colors.black26, c * 0.09));
    }
    final steps = math.max(3, (full.distance / (c * 0.3)).floor());
    for (var k = 1; k < steps; k++) {
      final p = a + full * (k / steps);
      canvas.drawLine(p + perp, p - perp, stroke(woodDark, c * 0.065));
      canvas.drawLine(p + perp, p - perp, stroke(wood, c * 0.035));
    }
    for (final s in [perp, -perp]) {
      canvas.drawLine(a + s, b + s, stroke(woodDark, c * 0.085));
      canvas.drawLine(a + s, b + s, stroke(wood, c * 0.05));
      canvas.drawLine(a + s - perp * 0.12, b + s - perp * 0.12, stroke(const Color(0xFFF0C58E), c * 0.015));
    }
  }

  /* ---- snakes: wavy spotted body, head at the top square ---- */

  static Path snakePath(int head, int tail, double c) {
    final p0 = cellCenter(head) * c;
    final p1 = cellCenter(tail) * c;
    final d = p1 - p0;
    final len = d.distance;
    final perp = Offset(-d.dy, d.dx) / len;
    final waves = math.max(1.0, (len / (c * 2.6)).roundToDouble());
    final amp = math.min(c * 0.42, len * 0.16);
    final path = Path()..moveTo(p0.dx, p0.dy);
    const n = 60;
    for (var k = 1; k <= n; k++) {
      final t = k / n;
      final env = math.sin(math.pi * t).clamp(0.0, 1.0); // calm at both ends
      final p = p0 + d * t + perp * (amp * env * math.sin(2 * math.pi * waves * t));
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  void _snake(Canvas canvas, int head, int tail, double c, (Color, Color) look) {
    final (color, spotCol) = look;
    final metric = snakePath(head, tail, c).computeMetrics().first;
    final total = metric.length;
    final step = c * 0.045;
    final n = (total / step).ceil();
    double width(double t) => c * (0.165 * (1 - 0.78 * t) + 0.03);
    final tans = [for (var k = 0; k <= n; k++) metric.getTangentForOffset(total * k / n)!];
    final pts = [for (final t in tans) t.position];
    final outline = Color.lerp(color, Colors.black, 0.6)!;
    final light = Color.lerp(color, Colors.white, 0.5)!;
    // shadow, outline, body, shine
    for (var k = n; k >= 0; k--) {
      canvas.drawCircle(pts[k] + Offset(c * 0.04, c * 0.05), width(k / n), Paint()..color = Colors.black.withValues(alpha: 0.12));
    }
    for (var k = n; k >= 0; k--) {
      canvas.drawCircle(pts[k], width(k / n) + c * 0.022, Paint()..color = outline);
    }
    for (var k = n; k >= 0; k--) {
      canvas.drawCircle(pts[k], width(k / n), Paint()..color = color);
    }
    for (var k = n; k >= 0; k--) {
      final w = width(k / n);
      canvas.drawCircle(pts[k] + Offset(-w * 0.3, -w * 0.3), w * 0.38, Paint()..color = light.withValues(alpha: 0.6));
    }
    // spots along the back
    final spot = Paint()..color = spotCol;
    final every = (c * 0.22 / step).round();
    for (var k = every; k < n - 2; k += every) {
      final w = width(k / n);
      final nrm = Offset(-tans[k].vector.dy, tans[k].vector.dx);
      final side = (k ~/ every).isEven ? 1.0 : -1.0;
      canvas.drawOval(Rect.fromCenter(center: pts[k] + nrm * (w * 0.32 * side), width: w * 0.8, height: w * 0.62), spot);
    }

    // head
    final tan = tans.first;
    final h = pts.first;
    final dir = -tan.vector;
    final hr = c * 0.23;
    canvas.save();
    canvas.translate(h.dx, h.dy);
    canvas.rotate(math.atan2(dir.dy, dir.dx));
    final tongue = Paint()
      ..color = const Color(0xFFD7263D)
      ..strokeWidth = c * 0.03
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(hr * 1.1, 0)
        ..lineTo(hr * 1.65, 0)
        ..lineTo(hr * 1.95, -hr * 0.22)
        ..moveTo(hr * 1.65, 0)
        ..lineTo(hr * 1.95, hr * 0.22),
      tongue,
    );
    final headRect = Rect.fromCenter(center: Offset(hr * 0.25, 0), width: hr * 2.5, height: hr * 1.75);
    canvas.drawOval(headRect.inflate(c * 0.022), Paint()..color = outline);
    canvas.drawOval(headRect, Paint()..color = color);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(hr * 0.1, -hr * 0.3), width: hr * 1.3, height: hr * 0.5),
      Paint()..color = light.withValues(alpha: 0.6),
    );
    // smile
    canvas.drawArc(
      Rect.fromCenter(center: Offset(hr * 0.75, 0), width: hr * 0.9, height: hr * 0.9),
      -0.6,
      1.2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = c * 0.018
        ..strokeCap = StrokeCap.round
        ..color = outline,
    );
    for (final s in [-1.0, 1.0]) {
      final e = Offset(hr * 0.45, s * hr * 0.48);
      canvas.drawCircle(e, hr * 0.3, Paint()..color = Colors.white);
      canvas.drawCircle(
        e,
        hr * 0.3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.012
          ..color = outline,
      );
      canvas.drawCircle(e + Offset(hr * 0.1, 0), hr * 0.15, Paint()..color = Colors.black);
      canvas.drawCircle(e + Offset(hr * 0.05, -hr * 0.06), hr * 0.05, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  /* ---- tokens: pins on coloured rings ---- */

  void _tokens(Canvas canvas, double c) {
    final groups = <int, List<String>>{};
    final points = <String, Offset>{};
    final scales = <String, double>{};
    for (final s in game.seats) {
      final col = s.color;
      final sl = game.slide;
      if (sl != null && sl.color == col) {
        if (sl.snake) {
          final m = snakePath(sl.from, sl.to, c).computeMetrics().first;
          points[col] = m.getTangentForOffset(m.length * sl.t)!.position;
        } else {
          points[col] = Offset.lerp(cellCenter(sl.from) * c, cellCenter(sl.to) * c, sl.t)!;
        }
        continue;
      }
      groups.putIfAbsent(math.max(0, game.shown[col]!), () => []).add(col);
    }
    groups.forEach((cell, cols) {
      final waiting = cell == 0; // not on the board yet: wait on START
      for (var k = 0; k < cols.length; k++) {
        var p = cellCenter(waiting ? 1 : cell) * c;
        if (waiting) {
          p += Offset((k - (cols.length - 1) / 2) * c * 0.24, -c * 0.02);
        } else if (cols.length > 1) {
          p += Offset((k - (cols.length - 1) / 2) * c * 0.3, (k.isEven ? -1 : 1) * c * 0.06);
        }
        points[cols[k]] = p;
        scales[cols[k]] = waiting ? 0.42 : (cols.length > 1 ? 0.55 : 0.72);
      }
    });
    final t = pulse.value * 2 * math.pi;
    final order = points.keys.toList()
      ..sort((a, b) {
        if ((a == game.current) != (b == game.current)) return a == game.current ? 1 : -1;
        return points[a]!.dy.compareTo(points[b]!.dy);
      });
    for (final col in order) {
      final spot = points[col]!.translate(0, c * 0.22);
      final u = c * (scales[col] ?? 0.72);
      final pc = playerColor(col);
      // coloured ring the pin stands in
      final ring = Rect.fromCenter(center: spot, width: u * 0.85, height: u * 0.42);
      canvas.drawOval(ring, Paint()..color = Colors.white.withValues(alpha: 0.85));
      canvas.drawOval(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * 0.1
          ..color = pc,
      );
      var tip = spot;
      if (col == game.current && game.phase != 'over') tip = tip.translate(0, -c * 0.12 * math.sin(t).abs());
      drawPin(canvas, tip, u, pc, shadowTip: spot);
    }
  }

  /* ---- labels & icons ---- */

  void _crown(Canvas canvas, Offset center, double r) {
    final path = Path()
      ..moveTo(center.dx - r, center.dy + r * 0.55)
      ..lineTo(center.dx - r, center.dy - r * 0.35)
      ..lineTo(center.dx - r * 0.5, center.dy + r * 0.05)
      ..lineTo(center.dx, center.dy - r * 0.6)
      ..lineTo(center.dx + r * 0.5, center.dy + r * 0.05)
      ..lineTo(center.dx + r, center.dy - r * 0.35)
      ..lineTo(center.dx + r, center.dy + r * 0.55)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFF7B928));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFA0661A),
    );
    for (final x in [-1.0, 0.0, 1.0]) {
      canvas.drawCircle(Offset(center.dx + x * r, center.dy - (x == 0 ? r * 0.6 : r * 0.35)), r * 0.15, Paint()..color = const Color(0xFFF7B928));
    }
  }

  void _startArrow(Canvas canvas, Offset center, double r) {
    final path = Path()
      ..moveTo(center.dx - r, center.dy - r * 0.35)
      ..lineTo(center.dx, center.dy - r * 0.35)
      ..lineTo(center.dx, center.dy - r * 0.8)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx, center.dy + r * 0.8)
      ..lineTo(center.dx, center.dy + r * 0.35)
      ..lineTo(center.dx - r, center.dy + r * 0.35)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF6CC24A));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF2E6B1F),
    );
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: 'Roboto', fontSize: size, fontWeight: FontWeight.w900, color: color, height: 1),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant SnakesBoardPainter oldDelegate) => true;
}
