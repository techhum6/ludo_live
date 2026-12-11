import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/settings.dart';
import '../ludo_board.dart';
import 'ludo_engine.dart';

/// One seat at the table.
class Seat {
  Seat({required this.color, required this.name, required this.avatar, this.isBot = false, this.isLocalHuman = false, this.online = true, this.id});
  final String color, name, avatar;
  final bool isBot, isLocalHuman, online;
  final String? id;
}

Map<String, List<int>> cloneTokens(Map<String, List<int>> t) => {for (final e in t.entries) e.key: List<int>.from(e.value)};

/// What the Ludo table UI needs. Implemented by the offline game and the online client.
abstract class LudoController extends ChangeNotifier {
  Map<String, List<int>> display = {
    for (final c in kAllColors) c: [-1, -1, -1, -1],
  };
  int diceFace = 6;
  bool diceRolling = false;
  Timer? _animTimer, _diceTimer;
  bool _disposed = false;

  List<String> get colors;
  String? get current; // whose turn (null when not playing)
  String get phase;
  String? get passReason;

  /// The last roll was the guaranteed 6 a player gets after being stuck at home.
  bool get luckyRoll => false;
  List<String> get finished;
  bool get isOver;
  List<Seat> get seats;
  bool get canRoll;
  Set<String> get movable;
  void roll();
  void move(int idx);

  bool get animating => _animTimer != null;
  Seat? seatOf(String? color) => seats.where((s) => s.color == color).firstOrNull;

  String get statusText {
    final cur = current;
    if (isOver) {
      final w = seatOf(finished.firstOrNull);
      return w == null ? 'Game over' : '🏆 ${w.isLocalHuman && !_multipleLocal ? 'You win!' : '${w.name} wins!'}';
    }
    if (cur == null) return '';
    final s = seatOf(cur);
    final mine = s?.isLocalHuman ?? false;
    final who = (mine && !_multipleLocal) ? 'Your' : "${s?.name ?? cur}'s";
    if (diceRolling) return 'Rolling…';
    if (animating) return 'Moving…';
    switch (phase) {
      case 'roll':
        return mine ? '$who turn — tap the dice!' : '${s?.name ?? cur} is thinking…';
      case 'move':
        if (luckyRoll) return mine ? '🍀 Lucky 6! Bring a pawn out' : '🍀 Lucky 6 for ${s?.name ?? cur}!';
        return mine ? 'Tap a glowing token' : '${s?.name ?? cur} is moving…';
      case 'pass':
        return passReason == 'three-sixes' ? 'Three 6s — turn lost!' : 'No moves possible';
    }
    return '';
  }

  bool get _multipleLocal => seats.where((s) => s.isLocalHuman).length > 1;

  void animateDice(int value, {VoidCallback? onDone}) {
    _diceTimer?.cancel();
    diceRolling = true;
    Sfx.play(Snd.dice);
    final rnd = math.Random();
    var n = 0;
    _diceTimer = Timer.periodic(const Duration(milliseconds: 65), (t) {
      if (++n >= 9) {
        t.cancel();
        _diceTimer = null;
        diceFace = value;
        diceRolling = false;
        if (value == 6) Sfx.play(Snd.six);
        onDone?.call();
      } else {
        var f = rnd.nextInt(6) + 1;
        if (f == diceFace) f = f % 6 + 1;
        diceFace = f;
      }
      safeNotify();
    });
    safeNotify();
  }

  /// Walks the token square by square, then applies captures.
  void animateMove(LudoMove m, Map<String, List<int>> finalTokens, {VoidCallback? onDone}) {
    _animTimer?.cancel();
    final d = cloneTokens(finalTokens);
    d[m.color]![m.token] = m.from;
    for (final c in m.captured) {
      d[c.color]![c.token] = c.pos;
    }
    display = d;
    final path = m.from == -1 ? [0] : [for (var p = m.from + 1; p <= m.to; p++) p];
    var i = 0;
    _animTimer = Timer.periodic(const Duration(milliseconds: 165), (t) {
      if (i < path.length) {
        display[m.color]![m.token] = path[i++];
        Sfx.play(Snd.step);
      } else {
        t.cancel();
        _animTimer = null;
        display = cloneTokens(latestTokens ?? finalTokens);
        if (m.captured.isNotEmpty) {
          Sfx.play(Snd.capture);
          Sfx.haptic(true);
        } else if (m.to == kHome) {
          celebrate(m.color);
        }
        onDone?.call();
      }
      safeNotify();
    });
    safeNotify();
  }

  /// Firework celebrations: bumps [celebrateSeq] so the table shows a new burst.
  int celebrateSeq = 0;
  String? celebrateColor;
  bool celebrateBig = false;

  /// [big] = a player finished all four pawns (full-screen show + fanfare),
  /// otherwise a single pawn reached home (small burst on the board).
  void celebrate(String color, {bool big = false}) {
    celebrateSeq++;
    celebrateColor = color;
    celebrateBig = big;
    Sfx.play(big ? Snd.win : Snd.home);
    Sfx.haptic(big);
    safeNotify();
  }

  /// Most recent authoritative token state (online games update it mid-animation).
  Map<String, List<int>>? get latestTokens => null;

  void stopAnimations() {
    _animTimer?.cancel();
    _animTimer = null;
    _diceTimer?.cancel();
    _diceTimer = null;
    diceRolling = false;
  }

  void safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopAnimations();
    super.dispose();
  }
}

/// Offline game on this phone: vs computer and/or pass & play.
class LocalLudoController extends LudoController {
  LocalLudoController(List<Seat> seats)
    : _seats = seats,
      engine = LudoEngine(seats.map((s) => s.color).toList(), firstTurn: math.Random().nextInt(seats.length)) {
    display = cloneTokens(engine.tokens);
    _later(900, _onTurnStart);
  }

  final List<Seat> _seats;
  final LudoEngine engine;
  final _rng = math.Random();
  final List<Timer> _timers = [];
  String? _lastTurnColor;
  bool _recorded = false;

  /// Called once when the game ends.
  VoidCallback? onGameOver;

  @override
  List<Seat> get seats => _seats;
  @override
  List<String> get colors => engine.colors;
  @override
  String? get current => engine.phase == 'over' ? null : engine.current;
  @override
  String get phase => engine.phase;
  @override
  String? get passReason => engine.passReason;
  @override
  bool get luckyRoll => engine.lucky;
  @override
  List<String> get finished => engine.finished;
  @override
  bool get isOver => engine.phase == 'over' && !animating;

  bool get _humanTurn => seatOf(engine.current)?.isLocalHuman ?? false;

  @override
  bool get canRoll => engine.phase == 'roll' && _humanTurn && !animating && !diceRolling;

  @override
  Set<String> get movable =>
      (engine.phase == 'move' && _humanTurn && !animating && !diceRolling) ? {for (final i in engine.moves) '${engine.current}:$i'} : const {};

  void _later(int ms, VoidCallback f) {
    late Timer t;
    t = Timer(Duration(milliseconds: ms), () {
      _timers.remove(t);
      f();
    });
    _timers.add(t);
  }

  @override
  void roll() {
    if (canRoll) _doRoll();
  }

  void _doRoll() {
    final v = engine.roll();
    animateDice(v, onDone: _afterRoll);
  }

  void _afterRoll() {
    if (engine.phase == 'pass') {
      _later(1000, () {
        engine.nextTurn();
        _onTurnStart();
      });
    } else if (engine.phase == 'move') {
      final bot = seatOf(engine.current)?.isBot ?? false;
      final distinct = engine.moves.map((i) => engine.tokens[engine.current]![i]).toSet();
      if (bot) {
        _later(500 + _rng.nextInt(300), () => _doMove(chooseBotMove(engine, _rng)));
      } else if (distinct.length == 1) {
        _later(350, () => _doMove(engine.moves.first));
      }
    }
    safeNotify();
  }

  @override
  void move(int idx) {
    if (movable.contains('${engine.current}:$idx')) _doMove(idx);
  }

  void _doMove(int idx) {
    if (engine.phase != 'move' || !engine.moves.contains(idx)) return;
    final r = engine.move(idx);
    animateMove(
      r.move,
      engine.tokens,
      onDone: () {
        if (r.won) celebrate(r.move.color, big: true);
        if (engine.phase == 'over') {
          _finish();
        } else {
          _onTurnStart();
        }
      },
    );
  }

  void _finish() {
    if (!_recorded) {
      _recorded = true;
      final humans = _seats.where((s) => s.isLocalHuman).toList();
      if (humans.length == 1 && _seats.any((s) => s.isBot)) {
        AppSettings.I.recordGame(won: engine.finished.first == humans.first.color);
      }
    }
    safeNotify();
    onGameOver?.call();
  }

  void _onTurnStart() {
    safeNotify();
    if (engine.phase == 'over') return;
    final seat = seatOf(engine.current)!;
    if (seat.isBot) {
      _later(650 + _rng.nextInt(350), _doRoll);
    } else if (_lastTurnColor != engine.current) {
      Sfx.play(Snd.turn, volume: 0.7);
    }
    _lastTurnColor = engine.current;
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    super.dispose();
  }
}
