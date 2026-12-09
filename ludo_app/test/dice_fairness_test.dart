import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_live/ludo/ludo_engine.dart';

/// Rolls the real game engine many times (with its 6 / extra-turn / three-sixes rules
/// in play) and checks every face comes up about 1/6 of the time.
void main() {
  test('dice is fair inside real games', () {
    final counts = List.filled(7, 0);
    var afterSix = 0, sixAfterSix = 0, prev = 0;
    var rolls = 0, games = 0;
    final rng = math.Random();
    while (rolls < 300000) {
      final e = LudoEngine(['red', 'green', 'yellow', 'blue'], firstTurn: 0);
      games++;
      var guard = 0;
      while (e.phase != 'over' && guard++ < 5000) {
        if (e.phase == 'roll') {
          final v = e.roll();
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
    print('Ludo engine: $rolls rolls over $games games\n${lines.join('\n')}\n'
        '  chi-square = ${chi.toStringAsFixed(2)} (fair if below 20.5)\n'
        '  6 right after a 6: ${(sixAfterSix / afterSix * 100).toStringAsFixed(2)}% (should be ~16.67%)');
    expect(chi, lessThan(20.5)); // 99.9% confidence, 5 degrees of freedom
    expect((sixAfterSix / afterSix - 1 / 6).abs(), lessThan(0.01));
  });
}
