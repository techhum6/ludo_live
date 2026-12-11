'use strict';
// Pure Ludo rules — no networking here, so it is easy to test.
//
// Token position (relative to its own colour):
//   -1      in base (yard)
//   0..50   on the shared 52-square track (0 = that colour's start square)
//   51..55  in that colour's home column
//   56      home (finished)

const crypto = require('crypto');

const COLORS = ['red', 'green', 'yellow', 'blue'];
const START = { red: 0, green: 13, yellow: 26, blue: 39 };
const SAFE = new Set([0, 8, 13, 21, 26, 34, 39, 47]); // start squares + star squares
const LAST_TRACK = 50;
const HOME = 56;
// A player whose pawns are all still at home gets a guaranteed 6 after this many
// turns in a row with nothing to move ("lucky roll").
const LUCKY_AFTER = 3;

function globalIndex(color, pos) {
  return pos >= 0 && pos <= LAST_TRACK ? (START[color] + pos) % 52 : null;
}

function canMove(pos, dice) {
  if (pos === -1) return dice === 6 || dice === 1; // a 1 or a 6 brings a pawn out
  return pos !== HOME && pos + dice <= HOME;
}

class LudoGame {
  /** @param {string[]} colors colours in play, in turn order */
  constructor(colors, firstTurn = 0) {
    this.colors = colors.slice();
    this.tokens = Object.fromEntries(colors.map((c) => [c, [-1, -1, -1, -1]]));
    this.turn = firstTurn % colors.length;
    this.phase = 'roll'; // roll | move | pass | over
    this.dice = null;
    this.rollSeq = 0;
    this.sixCount = 0;
    this.moves = [];
    this.passReason = null;
    this.finished = []; // colours in finishing order
    this.lastMove = null;
    this.moveSeq = 0;
    this.stuck = {}; // turns in a row each colour has been stuck with every pawn at home
    this.lucky = false; // the last roll was a guaranteed lucky 6
  }

  /** No pawn on the board yet (all at home base, or finished). */
  waitingAtBase(color) {
    const t = this.tokens[color];
    return t.includes(-1) && t.every((p) => p === -1 || p === HOME);
  }

  get current() {
    return this.colors[this.turn];
  }

  legalMoves(color, dice) {
    const out = [];
    this.tokens[color].forEach((pos, i) => {
      if (canMove(pos, dice)) out.push(i);
    });
    return out;
  }

  roll(value) {
    if (this.phase !== 'roll') throw new Error('Not time to roll');
    const c = this.current;
    this.lucky = value == null && this.waitingAtBase(c) && (this.stuck[c] || 0) >= LUCKY_AFTER;
    const v = this.lucky ? 6 : value ?? crypto.randomInt(1, 7);
    this.dice = v;
    this.rollSeq++;
    if (v === 6) this.sixCount++;

    if (this.sixCount >= 3) {
      this.moves = [];
      this.phase = 'pass';
      this.passReason = 'three-sixes';
      return { value: v, moves: [], threeSixes: true };
    }
    this.moves = this.legalMoves(this.current, v);
    this.phase = this.moves.length ? 'move' : 'pass';
    this.passReason = this.moves.length ? null : 'no-moves';
    this.stuck[c] = !this.moves.length && this.waitingAtBase(c) ? (this.stuck[c] || 0) + 1 : 0;
    return { value: v, moves: this.moves, threeSixes: false, lucky: this.lucky };
  }

  move(idx) {
    if (this.phase !== 'move') throw new Error('Not time to move');
    if (!this.moves.includes(idx)) throw new Error('Illegal move');

    const color = this.current;
    const from = this.tokens[color][idx];
    const to = from === -1 ? 0 : from + this.dice;
    this.tokens[color][idx] = to;

    const captured = [];
    if (to <= LAST_TRACK) {
      const g = globalIndex(color, to);
      if (!SAFE.has(g)) {
        for (const other of this.colors) {
          if (other === color) continue;
          this.tokens[other].forEach((p, j) => {
            if (globalIndex(other, p) === g) {
              captured.push({ color: other, token: j, pos: p });
              this.tokens[other][j] = -1;
            }
          });
        }
      }
    }

    const reachedHome = to === HOME;
    this.lastMove = { seq: ++this.moveSeq, color, token: idx, from, to, captured };
    this.moves = [];

    let won = false;
    if (this.tokens[color].every((p) => p === HOME)) {
      this.finished.push(color);
      won = true;
    }
    const remaining = this.colors.filter((c) => !this.finished.includes(c));
    if (remaining.length <= 1) {
      this.finished.push(...remaining);
      this.phase = 'over';
      return { from, to, captured, reachedHome, won, extra: false };
    }

    const extra = !won && (this.dice === 6 || captured.length > 0 || reachedHome);
    if (extra) this.phase = 'roll';
    else this.nextTurn();
    return { from, to, captured, reachedHome, won, extra };
  }

  nextTurn() {
    if (this.phase === 'over') return;
    this.sixCount = 0;
    this.moves = [];
    this.passReason = null;
    this.phase = 'roll';
    do {
      this.turn = (this.turn + 1) % this.colors.length;
    } while (this.finished.includes(this.current));
  }

  toJSON() {
    return {
      colors: this.colors,
      tokens: this.tokens,
      current: this.current,
      phase: this.phase,
      dice: this.dice,
      rollSeq: this.rollSeq,
      moves: this.moves,
      passReason: this.passReason,
      lucky: this.lucky,
      finished: this.finished,
      lastMove: this.lastMove,
    };
  }
}

module.exports = { LudoGame, COLORS, START, SAFE, HOME, globalIndex };
