import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_live/ludo/ludo_engine.dart';
import 'package:ludo_live/ludo_board.dart';
import 'package:ludo_live/snakes/snakes_game.dart';

void main() {
  test('track has 52 unique squares', () {
    expect(kTrack.length, 52);
    expect(kTrack.toSet().length, 52);
  });

  test('each colour starts on its own coloured square', () {
    expect(tokenPoint('red', 0, 0), const Offset(1.5, 6.5));
    expect(tokenPoint('green', 0, 0), const Offset(8.5, 1.5));
    expect(tokenPoint('yellow', 0, 0), const Offset(13.5, 8.5));
    expect(tokenPoint('blue', 0, 0), const Offset(6.5, 13.5));
    expect(tokenPoint('red', 0, 50), const Offset(0.5, 7.5));
    expect(tokenPoint('red', 0, 51), const Offset(1.5, 7.5));
  });

  test('capture sends the opponent home, safe squares protect', () {
    final e = LudoEngine(['red', 'yellow']);
    e.tokens['red']![0] = 10; // global 10
    e.tokens['yellow']![0] = 36; // yellow start 26 + 36 = 62 % 52 = 10
    e.roll(3);
    expect(e.phase, 'move');
    e.tokens['red']![0] = 7; // move from 7 by 3 → 10
    final r = e.move(0);
    expect(r.move.captured.length, 1);
    expect(e.tokens['yellow']![0], -1);
    expect(e.phase, 'roll'); // capture gives an extra turn
    expect(e.current, 'red');
  });

  test('bots finish whole games for 2, 3 and 4 players', () {
    final rng = math.Random(1);
    for (final colors in [
      ['red', 'yellow'],
      ['red', 'green', 'yellow'],
      ['red', 'green', 'yellow', 'blue'],
    ]) {
      for (var g = 0; g < 50; g++) {
        final e = LudoEngine(colors, rng: rng);
        var steps = 0;
        while (e.phase != 'over') {
          expect(++steps, lessThan(20000));
          if (e.phase == 'roll') {
            e.roll();
          } else if (e.phase == 'move') {
            e.move(chooseBotMove(e, rng));
          } else {
            e.nextTurn();
          }
        }
        expect(e.finished.toSet().length, colors.length);
      }
    }
  });

  test('smart bot beats a random bot most of the time', () {
    final rng = math.Random(5);
    var smartWins = 0;
    for (var g = 0; g < 200; g++) {
      final e = LudoEngine(['red', 'yellow'], firstTurn: g % 2, rng: rng);
      while (e.phase != 'over') {
        if (e.phase == 'roll') {
          e.roll();
        } else if (e.phase == 'move') {
          e.move(e.current == 'red' ? chooseBotMove(e, rng) : e.moves[rng.nextInt(e.moves.length)]);
        } else {
          e.nextTurn();
        }
      }
      if (e.finished.first == 'red') smartWins++;
    }
    expect(smartWins, greaterThan(120), reason: 'smart bot won $smartWins/200');
  });

  test('snakes & ladders board is consistent', () {
    expect(cellCenter(1), const Offset(0.5, 9.5));
    expect(cellCenter(10), const Offset(9.5, 9.5));
    expect(cellCenter(11), const Offset(9.5, 8.5));
    expect(cellCenter(100), const Offset(0.5, 0.5));
    for (final e in kLadders.entries) {
      expect(e.value, greaterThan(e.key));
    }
    for (final e in kSnakes.entries) {
      expect(e.value, lessThan(e.key));
    }
    final ends = {...kLadders.keys, ...kSnakes.keys};
    for (final t in [...kLadders.values, ...kSnakes.values]) {
      expect(ends.contains(t), isFalse, reason: '$t lands on another snake/ladder');
    }
  });
}
