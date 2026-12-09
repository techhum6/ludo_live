import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'common.dart';

/// One player's corner of the table: framed avatar with a name plate, and their own
/// dice tray. The dice sits in the tray of whoever's turn it is, so it is always
/// clear who is rolling. Used by Ludo and Snake Ludo.
class SeatPanel extends StatelessWidget {
  const SeatPanel({
    super.key,
    required this.avatar,
    required this.label,
    required this.color,
    required this.active,
    required this.canRoll,
    required this.diceFace,
    required this.diceRolling,
    required this.onRoll,
    required this.pulse,
    this.left = true,
    this.size = 60,
    this.rank = -1,
    this.tag,
  });

  final Widget avatar;
  final String label;
  final Color color;

  /// It's this player's turn (their tray holds the dice).
  final bool active;

  /// This phone may roll now (shows the pointing hand).
  final bool canRoll;
  final int diceFace;
  final bool diceRolling;
  final VoidCallback onRoll;
  final Animation<double> pulse;

  /// Avatar on the left with the tray to its right, or mirrored.
  final bool left;
  final double size;

  /// Finishing place (0 = first), or -1.
  final int rank;

  /// Small label on the avatar's corner, e.g. the square a player is on.
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final col = color;
    final dark = Color.lerp(col, Colors.black, 0.35)!;

    final framed = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          colors: active ? [Colors.white, col] : [Color.lerp(col, Colors.white, 0.3)!, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 4))],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(size * 0.24), child: avatar),
    );
    final plate = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      constraints: BoxConstraints(maxWidth: size + 46),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Color.lerp(col, Colors.white, 0.15)!, dark], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: Colors.white,
          shadows: [Shadow(color: Colors.black54, blurRadius: 2)],
        ),
      ),
    );
    final who = SizedBox(
      width: size + 6,
      height: size + 20,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          framed,
          Positioned(top: size - 8, child: plate),
          if (tag != null)
            Positioned(
              left: left ? -6 : null,
              right: left ? null : -6,
              top: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: col, width: 1.5),
                ),
                child: Text(
                  tag!,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white),
                ),
              ),
            ),
          if (rank >= 0) Positioned(right: -8, top: -10, child: Text(['🥇', '🥈', '🥉', '🏅'][rank], style: const TextStyle(fontSize: 24))),
        ],
      ),
    );

    final diceSize = size * 0.72;
    final traySize = diceSize + 16;
    final tray = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: traySize,
      height: traySize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(traySize * 0.26),
        gradient: active
            ? LinearGradient(colors: [Color.lerp(col, Colors.white, 0.25)!, dark], begin: Alignment.topLeft, end: Alignment.bottomRight)
            : LinearGradient(colors: [Colors.black.withValues(alpha: 0.25), Colors.black.withValues(alpha: 0.4)]),
        border: Border.all(color: active ? Colors.white : col.withValues(alpha: 0.5), width: active ? 2.5 : 1.5),
        boxShadow: active ? [BoxShadow(color: col.withValues(alpha: 0.6), blurRadius: 14, spreadRadius: 1)] : const [],
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: active
            ? DiceView(
                key: const ValueKey('dice'),
                face: diceFace,
                enabled: canRoll,
                rolling: diceRolling,
                pulse: pulse,
                onTap: onRoll,
                size: diceSize,
                color: Colors.white,
              )
            : Icon(Icons.casino_rounded, key: const ValueKey('idle'), size: diceSize * 0.6, color: col.withValues(alpha: 0.35)),
      ),
    );
    final dice = Padding(
      padding: EdgeInsets.only(bottom: 18, left: left ? 8 : 0, right: left ? 0 : 8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          tray,
          if (active && canRoll)
            Positioned(
              right: left ? -14 : null,
              left: left ? null : -14,
              bottom: -12,
              child: AnimatedBuilder(
                animation: pulse,
                builder: (_, child) => Transform.translate(offset: Offset(0, -6 * math.sin(pulse.value * 2 * math.pi).abs()), child: child),
                child: IgnorePointer(
                  child: Transform.flip(
                    flipX: !left,
                    child: const Icon(
                      Icons.touch_app_rounded,
                      size: 30,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Row(mainAxisSize: MainAxisSize.min, children: left ? [who, dice] : [dice, who]);
  }
}

/// Big rounded status pill shown under the board.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox(height: 38);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color.lerp(color, Colors.black, 0.25)!, Color.lerp(color, Colors.black, 0.6)!],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 14)],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: Colors.white,
          shadows: [Shadow(color: Colors.black54, blurRadius: 3)],
        ),
      ),
    );
  }
}
