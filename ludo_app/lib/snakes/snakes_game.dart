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
const _kSnakeColors = [
  Color(0xFF2ECC71),
  Color(0xFFE74C3C),
  Color(0xFF9B59B6),
  Color(0xFFF39C12),
  Color(0xFF1ABC9C),
  Color(0xFFE84393),
  Color(0xFF3498DB),
  Color(0xFF16A085),
];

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
      Sfx.play(Snd.step, volume: 0.8);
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

class SnakesBoardPainter extends CustomPainter {
  SnakesBoardPainter(this.game, this.pulse) : super(repaint: pulse);
  final SnakesController game;
  final Animation<double> pulse;

  static const _cellColors = [Color(0xFFFFF1B8), Color(0xFFFFD3A5), Color(0xFFCDEFC4), Color(0xFFC3E3FF), Color(0xFFFFCDE2)];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 10;
    // cells
    for (var n = 1; n <= 100; n++) {
      final p = cellCenter(n);
      final r = Rect.fromCenter(center: p * c, width: c, height: c);
      final row = (n - 1) ~/ 10, col = (n - 1) % 10;
      canvas.drawRect(r, Paint()..color = _cellColors[(row * 2 + col) % 5]);
      canvas.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.black.withValues(alpha: 0.08),
      );
      _text(canvas, n == 100 ? '🏁' : '$n', r.topLeft + Offset(c * 0.08, c * 0.04), c * (n == 100 ? 0.42 : 0.24), const Color(0xFF5D4037));
    }
    kLadders.forEach((a, b) => _ladder(canvas, cellCenter(a) * c, cellCenter(b) * c, c));
    var i = 0;
    kSnakes.forEach((a, b) => _snake(canvas, a, b, c, _kSnakeColors[i++ % _kSnakeColors.length]));
    _tokens(canvas, c);
  }

  void _ladder(Canvas canvas, Offset a, Offset b, double c) {
    final d = b - a;
    final len = d.distance;
    final dir = d / len;
    final perp = Offset(-dir.dy, dir.dx) * (c * 0.2);
    final shadow = Paint()
      ..color = Colors.black26
      ..strokeWidth = c * 0.13
      ..strokeCap = StrokeCap.round;
    final rail = Paint()
      ..color = const Color(0xFF8D5524)
      ..strokeWidth = c * 0.1
      ..strokeCap = StrokeCap.round;
    final rung = Paint()
      ..color = const Color(0xFFC68642)
      ..strokeWidth = c * 0.075
      ..strokeCap = StrokeCap.round;
    const sh = Offset(3, 4);
    for (final s in [perp, -perp]) {
      canvas.drawLine(a + s + sh, b + s + sh, shadow);
    }
    final steps = (len / (c * 0.38)).floor();
    for (var k = 1; k < steps; k++) {
      final p = a + d * (k / steps);
      canvas.drawLine(p + perp, p - perp, rung);
    }
    for (final s in [perp, -perp]) {
      canvas.drawLine(a + s, b + s, rail);
    }
  }

  static Path snakePath(int head, int tail, double c) {
    final p0 = cellCenter(head) * c;
    final p3 = cellCenter(tail) * c;
    final d = p3 - p0;
    final len = d.distance;
    final perp = Offset(-d.dy, d.dx) / len;
    final amp = math.min(c * 1.1, len * 0.28);
    final p1 = p0 + d * 0.33 + perp * amp;
    final p2 = p0 + d * 0.66 - perp * amp;
    return Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);
  }

  void _snake(Canvas canvas, int head, int tail, double c, Color color) {
    final metric = snakePath(head, tail, c).computeMetrics().first;
    final total = metric.length;
    final n = (total / (c * 0.06)).ceil();
    double width(double t) => c * (0.2 * (1 - 0.75 * t) + 0.03);
    final pts = [for (var k = 0; k <= n; k++) metric.getTangentForOffset(total * k / n)!.position];
    final outline = Paint()..color = Color.lerp(color, Colors.black, 0.55)!;
    for (var k = n; k >= 0; k--) {
      canvas.drawCircle(pts[k] + const Offset(2, 3), width(k / n) + 1, Paint()..color = Colors.black12);
    }
    for (var k = n; k >= 0; k--) {
      canvas.drawCircle(pts[k], width(k / n) + c * 0.025, outline);
    }
    final light = Color.lerp(color, Colors.white, 0.45)!;
    for (var k = n; k >= 0; k--) {
      final stripe = ((k * c * 0.06) / (c * 0.3)).floor().isEven;
      canvas.drawCircle(pts[k], width(k / n), Paint()..color = stripe ? color : light);
    }
    // head
    final tan = metric.getTangentForOffset(0)!;
    final h = pts.first;
    final dir = -tan.vector; // pointing away from the body
    final hr = c * 0.27;
    canvas.save();
    canvas.translate(h.dx, h.dy);
    canvas.rotate(math.atan2(dir.dy, dir.dx));
    final tongue = Paint()
      ..color = Colors.redAccent
      ..strokeWidth = c * 0.035
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(hr * 0.9, 0)
        ..lineTo(hr * 1.5, 0)
        ..moveTo(hr * 1.5, 0)
        ..lineTo(hr * 1.75, -hr * 0.2)
        ..moveTo(hr * 1.5, 0)
        ..lineTo(hr * 1.75, hr * 0.2),
      tongue,
    );
    final headRect = Rect.fromCenter(center: Offset.zero, width: hr * 2.2, height: hr * 1.8);
    canvas.drawOval(headRect.inflate(c * 0.025), outline);
    canvas.drawOval(headRect, Paint()..color = color);
    for (final s in [-1.0, 1.0]) {
      final e = Offset(hr * 0.35, s * hr * 0.45);
      canvas.drawCircle(e, hr * 0.28, Paint()..color = Colors.white);
      canvas.drawCircle(e + Offset(hr * 0.08, 0), hr * 0.14, Paint()..color = Colors.black);
    }
    canvas.restore();
  }

  void _tokens(Canvas canvas, double c) {
    final groups = <int, List<String>>{};
    final points = <String, Offset>{};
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
      final p = game.shown[col]!;
      if (p <= 0) continue;
      groups.putIfAbsent(p, () => []).add(col);
    }
    groups.forEach((cell, cols) {
      for (var k = 0; k < cols.length; k++) {
        var p = cellCenter(cell) * c;
        if (cols.length > 1) {
          final a = k / cols.length * 2 * math.pi - math.pi / 4;
          p += Offset(math.cos(a), math.sin(a)) * c * 0.2;
        }
        points[cols[k]] = p;
      }
    });
    final t = pulse.value * 2 * math.pi;
    // current player on top
    final order = points.keys.toList()..sort((a, b) => (a == game.current ? 1 : 0) - (b == game.current ? 1 : 0));
    for (final col in order) {
      var p = points[col]!;
      final shadow = p;
      if (col == game.current && game.phase != 'over') p = p.translate(0, -c * 0.08 * math.sin(t).abs());
      drawPawn(canvas, p, c * 0.3, playerColor(col), shadowAt: shadow);
    }
  }

  void _text(Canvas canvas, String s, Offset at, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant SnakesBoardPainter oldDelegate) => true;
}
