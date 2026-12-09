import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ludo_board.dart';
import '../ui/common.dart';
import '../ui/seat_panel.dart';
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
    BoardPainter make(BoardLayer layer) =>
        BoardPainter(tokens: c.display, active: active, movable: c.movable, current: c.current, names: const {}, pulse: _pulse, layer: layer);
    final pins = make(BoardLayer.tokens);
    _painter = pins;
    const radius = BorderRadius.all(Radius.circular(14));
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xFF9A9A9A),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          // Squares, clipped to the rounded board.
          ClipRRect(
            borderRadius: radius,
            child: ColoredBox(
              color: Colors.white,
              child: CustomPaint(painter: make(BoardLayer.board)),
            ),
          ),
          // Pins are taller than a square, so they may poke out past the board's top edge.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _onTap(d.localPosition),
            child: CustomPaint(painter: pins),
          ),
          if (_smallFx != null) ClipRRect(borderRadius: radius, child: _smallFx!),
          if (widget.boardOverlay != null) ClipRRect(borderRadius: radius, child: widget.boardOverlay!),
        ],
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
    return SeatPanel(
      avatar: avatar,
      label: '${seat.isBot ? '🤖 ' : ''}$label${seat.online ? '' : ' (offline)'}',
      color: col,
      active: active,
      canRoll: c.canRoll,
      diceFace: c.diceFace,
      diceRolling: c.diceRolling,
      onRoll: c.roll,
      pulse: _pulse,
      left: left,
      size: size,
      rank: rank,
    );
  }

  Widget _statusPill() => StatusPill(text: c.statusText, color: c.current == null ? kGold : playerColor(c.current));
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
