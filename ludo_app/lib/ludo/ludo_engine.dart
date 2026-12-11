import 'dart:math' as math;

/// Ludo rules for offline games (same rules as server/game.js).
///
/// Token position (relative to its colour):
///   -1 base · 0..50 shared track · 51..55 home column · 56 home.
const kStartIndex = {'red': 0, 'green': 13, 'yellow': 26, 'blue': 39};
const kSafeSquares = {0, 8, 13, 21, 26, 34, 39, 47};
const kLastTrack = 50;
const kHome = 56;

/// A player whose pawns are all still at home gets a guaranteed 6 after this many
/// turns in a row with nothing to move ("lucky roll").
const kLuckyAfter = 3;

int? globalIndex(String color, int pos) => pos >= 0 && pos <= kLastTrack ? (kStartIndex[color]! + pos) % 52 : null;

bool canMoveToken(int pos, int dice) {
  if (pos == -1) return dice == 6 || dice == 1; // a 1 or a 6 brings a pawn out
  return pos != kHome && pos + dice <= kHome;
}

typedef Captured = ({String color, int token, int pos});

class LudoMove {
  LudoMove({required this.seq, required this.color, required this.token, required this.from, required this.to, required this.captured});
  final int seq, token, from, to;
  final String color;
  final List<Captured> captured;
}

class MoveResult {
  MoveResult(this.move, {required this.reachedHome, required this.won, required this.extra});
  final LudoMove move;
  final bool reachedHome, won, extra;
}

class LudoEngine {
  LudoEngine(List<String> colors, {int firstTurn = 0, math.Random? rng})
    : colors = List.of(colors),
      tokens = {
        for (final c in colors) c: [-1, -1, -1, -1],
      },
      turn = firstTurn % colors.length,
      _rng = rng ?? math.Random();

  final List<String> colors;
  final Map<String, List<int>> tokens;
  final math.Random _rng;
  int turn;
  String phase = 'roll'; // roll | move | pass | over
  int? dice;
  int sixCount = 0;
  List<int> moves = [];
  String? passReason;
  final List<String> finished = [];
  LudoMove? lastMove;
  int _seq = 0;

  /// Turns in a row each colour has been stuck with every pawn at home.
  final Map<String, int> stuck = {};

  /// The last roll was a guaranteed lucky 6.
  bool lucky = false;

  /// No pawn on the board yet (all at home base, or finished).
  bool waitingAtBase(String color) {
    final t = tokens[color]!;
    return t.contains(-1) && t.every((p) => p == -1 || p == kHome);
  }

  String get current => colors[turn];

  List<int> legalMoves(String color, int d) => [
    for (var i = 0; i < 4; i++)
      if (canMoveToken(tokens[color]![i], d)) i,
  ];

  int roll([int? value]) {
    assert(phase == 'roll');
    final c = current;
    lucky = value == null && waitingAtBase(c) && (stuck[c] ?? 0) >= kLuckyAfter;
    final v = lucky ? 6 : (value ?? _rng.nextInt(6) + 1);
    dice = v;
    if (v == 6) sixCount++;
    if (sixCount >= 3) {
      moves = [];
      phase = 'pass';
      passReason = 'three-sixes';
      return v;
    }
    moves = legalMoves(current, v);
    phase = moves.isEmpty ? 'pass' : 'move';
    passReason = moves.isEmpty ? 'no-moves' : null;
    stuck[c] = moves.isEmpty && waitingAtBase(c) ? (stuck[c] ?? 0) + 1 : 0;
    return v;
  }

  /// Where a token would land, and who it would capture — without moving.
  ({int to, List<Captured> captured}) preview(String color, int idx, int d) {
    final from = tokens[color]![idx];
    final to = from == -1 ? 0 : from + d;
    final caps = <Captured>[];
    final g = globalIndex(color, to);
    if (g != null && !kSafeSquares.contains(g)) {
      for (final o in colors) {
        if (o == color) continue;
        for (var j = 0; j < 4; j++) {
          final p = tokens[o]![j];
          if (globalIndex(o, p) == g) caps.add((color: o, token: j, pos: p));
        }
      }
    }
    return (to: to, captured: caps);
  }

  MoveResult move(int idx) {
    assert(phase == 'move' && moves.contains(idx));
    final color = current;
    final from = tokens[color]![idx];
    final pv = preview(color, idx, dice!);
    tokens[color]![idx] = pv.to;
    for (final c in pv.captured) {
      tokens[c.color]![c.token] = -1;
    }
    final reachedHome = pv.to == kHome;
    final m = LudoMove(seq: ++_seq, color: color, token: idx, from: from, to: pv.to, captured: pv.captured);
    lastMove = m;
    moves = [];

    var won = false;
    if (tokens[color]!.every((p) => p == kHome)) {
      finished.add(color);
      won = true;
    }
    final remaining = colors.where((c) => !finished.contains(c)).toList();
    if (remaining.length <= 1) {
      finished.addAll(remaining);
      phase = 'over';
      return MoveResult(m, reachedHome: reachedHome, won: won, extra: false);
    }
    final extra = !won && (dice == 6 || pv.captured.isNotEmpty || reachedHome);
    if (extra) {
      phase = 'roll';
    } else {
      nextTurn();
    }
    return MoveResult(m, reachedHome: reachedHome, won: won, extra: extra);
  }

  void nextTurn() {
    if (phase == 'over') return;
    sixCount = 0;
    moves = [];
    passReason = null;
    phase = 'roll';
    do {
      turn = (turn + 1) % colors.length;
    } while (finished.contains(current));
  }
}

/// Computer player: scores each legal move with simple Ludo strategy.
int chooseBotMove(LudoEngine e, math.Random rng) {
  final color = e.current;
  final d = e.dice!;
  var best = e.moves.first;
  var bestScore = -1e9;
  for (final i in e.moves) {
    final from = e.tokens[color]![i];
    final pv = e.preview(color, i, d);
    final to = pv.to;
    var s = 0.0;
    if (pv.captured.isNotEmpty) s += 120 + pv.captured.first.pos * 1.5; // hurt them more when they were far along
    if (to == kHome) s += 90;
    if (from <= kLastTrack && to > kLastTrack && to != kHome) s += 55; // into the home column = safe
    if (from == -1) s += 70 - 8 * e.tokens[color]!.where((p) => p >= 0 && p < kHome).length;
    final gTo = globalIndex(color, to);
    if (gTo != null && kSafeSquares.contains(gTo)) s += 25;
    final dangerNow =
        from >= 0 && from <= kLastTrack && !kSafeSquares.contains(globalIndex(color, from)) && _threat(e, color, globalIndex(color, from)!) > 0;
    final dangerAfter = gTo != null && !kSafeSquares.contains(gTo) && _threat(e, color, gTo) > 0;
    if (dangerNow && !dangerAfter) s += 45 + from * 0.6;
    if (dangerAfter) s -= 40 + to * 0.6;
    s += to * 0.4; // general progress
    s += rng.nextDouble() * 6; // a little personality
    if (s > bestScore) {
      bestScore = s;
      best = i;
    }
  }
  return best;
}

/// How many opponent tokens sit 1..6 squares behind global square [g].
int _threat(LudoEngine e, String color, int g) {
  var n = 0;
  for (final o in e.colors) {
    if (o == color || e.finished.contains(o)) continue;
    for (final p in e.tokens[o]!) {
      final og = globalIndex(o, p);
      if (og == null) continue;
      final dist = (g - og + 52) % 52;
      if (dist >= 1 && dist <= 6 && p + dist <= kLastTrack) n++;
    }
    // A token waiting in base threatens the start square.
    if (g == kStartIndex[o] && e.tokens[o]!.contains(-1)) n++;
  }
  return n;
}
