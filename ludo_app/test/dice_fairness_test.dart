import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_live/ludo/ludo_engine.dart';

/// Rolls the real game engine many times (with its 6 / extra-turn / three-sixes rules
/// in play) and checks every face comes up about 1/6 of the time.
void main() {
  test('dice is fair inside real games', () {
    final counts = List.filled(7, 0);
    var afterSix = 0, sixAfterSix = 0, prev = 0;
    var rolls = 0, games = 0, lucky = 0;
    final rng = math.Random();
    while (rolls < 300000) {
      final e = LudoEngine(['red', 'green', 'yellow', 'blue'], firstTurn: 0);
      games++;
      var guard = 0;
      while (e.phase != 'over' && guard++ < 5000) {
        if (e.phase == 'roll') {
          final v = e.roll();
          if (e.lucky) {
            // The guaranteed 6 after being stuck at home is a rule, not the dice.
            lucky++;
            prev = 0;
            continue;
          }
          counts[v]++;
          rolls++;
          if (prev == 6) {
            afterSix++;
            if (v == 6) sixAfterSix++;
          }
          prev = v;
        } else if (e.phase == 'move') {
          e.move(chooseBotMove(e, rng));
        } else {
          e.nextTurn();
        }
      }
    }
    final expected = rolls / 6;
    var chi = 0.0;
    final lines = <String>[];
    for (var f = 1; f <= 6; f++) {
      chi += math.pow(counts[f] - expected, 2) / expected;
      lines.add('  $f: ${counts[f]}  (${(counts[f] / rolls * 100).toStringAsFixed(2)}%)');
    }
    // ignore: avoid_print
    print(
      'Ludo engine: $rolls fair rolls over $games games (+$lucky lucky 6s)\n${lines.join('\n')}\n'
      '  chi-square = ${chi.toStringAsFixed(2)} (fair if below 20.5)\n'
      '  6 right after a 6: ${(sixAfterSix / afterSix * 100).toStringAsFixed(2)}% (should be ~16.67%)',
    );
    expect(chi, lessThan(20.5)); // 99.9% confidence, 5 degrees of freedom
    expect((sixAfterSix / afterSix - 1 / 6).abs(), lessThan(0.01));
  });

  test('a 1 or a 6 brings a pawn out; other numbers do not', () {
    for (var d = 1; d <= 6; d++) {
      final e = LudoEngine(['red', 'yellow']);
      e.roll(d);
      expect(e.moves.isNotEmpty, d == 1 || d == 6, reason: 'dice $d');
      if (d == 1) {
        e.move(0);
        expect(e.tokens['red']![0], 0); // lands on the start square
        expect(e.current, 'yellow'); // a 1 gives no extra turn
      }
    }
  });

  test('stuck at home for 3 turns gives a lucky 6', () {
    final e = LudoEngine(['red', 'yellow']);
    for (var turn = 0; turn < 3; turn++) {
      e.roll(3); // red: nothing to move
      expect(e.phase, 'pass');
      e.nextTurn();
      e.roll(4); // yellow: nothing either
      e.nextTurn();
    }
    expect(e.stuck['red'], 3);
    final v = e.roll(); // red's 4th turn
    expect(v, 6);
    expect(e.lucky, isTrue);
    e.move(0);
    expect(e.stuck['red'], 0);
    // Once a pawn is out there are no more lucky rolls.
    expect(e.waitingAtBase('red'), isFalse);
  });
}
