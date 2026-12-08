import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ludo_board.dart';
import '../ui/common.dart';
import 'ludo_controller.dart';

/// Lets the online screen show a live video tile instead of an emoji avatar.
typedef AvatarBuilder = Widget? Function(Seat seat, double size, bool active);

/// Board + the four player corners (avatar, name, dice). Used by every Ludo mode.
class LudoTable extends StatefulWidget {
  const LudoTable({super.key, required this.controller, this.avatarBuilder, this.boardOverlay, this.avatarSize = 60});

  final LudoController controller;
  final AvatarBuilder? avatarBuilder;
  final Widget? boardOverlay;
  final double avatarSize;

  @override
  State<LudoTable> createState() => _LudoTableState();
}

class _LudoTableState extends State<LudoTable> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();
  BoardPainter? _painter;

  LudoController get c => widget.controller;

  // Celebration overlays, rebuilt whenever the controller fires a new one.
  int _fxSeq = 0;
  Widget? _smallFx, _bigFx, _banner;

  void _syncCelebration() {
    if (c.celebrateSeq == _fxSeq) return;
    _fxSeq = c.celebrateSeq;
    final color = c.celebrateColor;
    final col = playerColor(color);
    if (c.celebrateBig) {
      _bigFx = Fireworks(
        key: ValueKey('big$_fxSeq'),
        rockets: 10,
        duration: const Duration(milliseconds: 4800),
        area: const Rect.fromLTRB(0.1, 0.05, 0.9, 0.6),
      );
      final seat = c.seatOf(color);
      final multipleLocal = c.seats.where((s) => s.isLocalHuman).length > 1;
      final who = seat == null ? '' : (seat.isLocalHuman && !multipleLocal ? 'YOU' : seat.name.toUpperCase());
      final place = c.finished.indexOf(color ?? '');
      final text = place <= 0 ? '$who WIN${who == 'YOU' ? '' : 'S'}!' : '$who FINISHED #${place + 1}';
      _banner = _CelebrationBanner(key: ValueKey('banner$_fxSeq'), text: text, color: col);
    } else {
      _smallFx = Fireworks(
        key: ValueKey('small$_fxSeq'),
        rockets: 3,
        duration: const Duration(milliseconds: 2600),
        area: const Rect.fromLTRB(0.3, 0.25, 0.7, 0.55),
        scale: 0.55,
        colors: [col, Color.lerp(col, Colors.white, 0.5)!, kGold, Colors.white],
      );
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _onTap(Offset p) {
    TokenHit? best;
    var bestD = double.infinity;
    for (final h in _painter?.hits ?? <TokenHit>[]) {
      if (!h.movable) continue;
      final d = (h.center - p).distance;
      if (d < h.radius * 2 && d < bestD) {
        best = h;
        bestD = d;
      }
    }
    if (best != null) c.move(best.idx);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final panelH = widget.avatarSize + 30;
          final board = math.min(box.maxWidth - 16, box.maxHeight - panelH * 2 - 70).clamp(200.0, 900.0);
          _syncCelebration();
          return Center(
            child: SizedBox(
              width: board,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: panelH,
                        child: Row(children: [_panel('red', true), const Spacer(), _panel('green', false)]),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(width: board, height: board, child: _board()),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: panelH,
                        child: Row(children: [_panel('blue', true), const Spacer(), _panel('yellow', false)]),
                      ),
                      const SizedBox(height: 10),
                      _statusPill(),
                    ],
                  ),
                  if (_bigFx != null) ...[
                    Positioned(left: -40, right: -40, top: -60, bottom: 0, child: _bigFx!),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: panelH + board * 0.08,
                      child: Center(child: _banner!),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _board() {
    final active = c.colors.isEmpty ? kAllColors : c.colors;
    final painter = BoardPainter(tokens: c.display, active: active, movable: c.movable, current: c.current, names: const {}, pulse: _pulse);
    _painter = painter;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF0B3), Color(0xFFFFC93C), Color(0xFFB86E00), Color(0xFFFFD86B)],
          stops: [0, .35, .75, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black87, blurRadius: 22, offset: Offset(0, 10)),
          BoxShadow(color: Color(0x55FFC93C), blurRadius: 30, spreadRadius: 2),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFF6B3F00)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTapUp: (d) => _onTap(d.localPosition),
                  child: CustomPaint(painter: painter),
                ),
              ),
              if (_smallFx != null) Positioned.fill(child: _smallFx!),
              if (widget.boardOverlay != null) Positioned.fill(child: widget.boardOverlay!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel(String color, bool left) {
    final seat = c.seatOf(color);
    if (seat == null || !c.colors.contains(color)) return const SizedBox(width: 10);
    final active = c.current == color;
    final rank = c.finished.indexOf(color);
    final col = playerColor(color);
    final size = widget.avatarSize;

    final avatar = AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) {
        final glow = active ? 0.5 + 0.5 * math.sin(_pulse.value * 2 * math.pi) : 0.0;
        return widget.avatarBuilder?.call(seat, size, active) ??
            AvatarBadge(avatar: seat.avatar, color: col, size: size, glow: glow, dim: !seat.online);
      },
    );
    final multipleLocal = c.seats.where((s) => s.isLocalHuman).length > 1;
    final label = seat.isLocalHuman && !multipleLocal ? 'You' : seat.name;
    final dark = Color.lerp(col, Colors.black, 0.35)!;

    // Avatar in a colour frame, name plate overlapping its bottom edge.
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
        '${seat.isBot ? '🤖 ' : ''}$label${seat.online ? '' : ' (offline)'}',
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
          if (rank >= 0) Positioned(right: -8, top: -10, child: Text(['🥇', '🥈', '🥉', '🏅'][rank], style: const TextStyle(fontSize: 24))),
        ],
      ),
    );

    // Dice tray: every player has one; the dice sits in the tray of whoever's turn it is.
    final diceSize = size * 0.72;
    final traySize = diceSize + 16;
    final myRoll = active && c.canRoll;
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
                face: c.diceFace,
                enabled: c.canRoll,
                rolling: c.diceRolling,
                pulse: _pulse,
                onTap: c.roll,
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
          if (myRoll)
            Positioned(
              right: left ? -14 : null,
              left: left ? null : -14,
              bottom: -12,
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) => Transform.translate(offset: Offset(0, -6 * math.sin(_pulse.value * 2 * math.pi).abs()), child: child),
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
    return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: left ? [who, dice] : [dice, who]);
  }

  Widget _statusPill() {
    final text = c.statusText;
    if (text.isEmpty) return const SizedBox(height: 38);
    final col = c.current == null ? kGold : playerColor(c.current);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color.lerp(col, Colors.black, 0.25)!, Color.lerp(col, Colors.black, 0.6)!],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
        boxShadow: [BoxShadow(color: col.withValues(alpha: 0.45), blurRadius: 14)],
      ),
      child: Text(
        text,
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

/// "YOU WIN!" ribbon that pops in over the board, then fades away.
class _CelebrationBanner extends StatefulWidget {
  const _CelebrationBanner({super.key, required this.text, required this.color});
  final String text;
  final Color color;

  @override
  State<_CelebrationBanner> createState() => _CelebrationBannerState();
}

class _CelebrationBannerState extends State<_CelebrationBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, child) {
          final t = _a.value * 3.6; // seconds
          final pop = Curves.elasticOut.transform((t / 0.8).clamp(0.0, 1.0));
          final fade = t < 2.9 ? 1.0 : (1 - (t - 2.9) / 0.7).clamp(0.0, 1.0);
          return Opacity(
            opacity: fade,
            child: Transform.scale(scale: 0.3 + 0.7 * pop, child: child),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color.lerp(widget.color, Colors.white, 0.2)!, Color.lerp(widget.color, Colors.black, 0.35)!],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kGold, width: 3),
            boxShadow: [
              const BoxShadow(color: Colors.black54, blurRadius: 14, offset: Offset(0, 6)),
              BoxShadow(color: kGold.withValues(alpha: 0.6), blurRadius: 24),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🏆', style: TextStyle(fontSize: 30)),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedTitle(widget.text, size: 26)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
