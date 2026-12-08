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
      builder: (context, _) => LayoutBuilder(builder: (context, box) {
        final panelH = widget.avatarSize + 30;
        final board = math.min(box.maxWidth - 16, box.maxHeight - panelH * 2 - 70).clamp(200.0, 900.0);
        return Center(
          child: SizedBox(
            width: board,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: panelH, child: Row(children: [_panel('red', true), const Spacer(), _panel('green', false)])),
              const SizedBox(height: 6),
              SizedBox(width: board, height: board, child: _board()),
              const SizedBox(height: 6),
              SizedBox(height: panelH, child: Row(children: [_panel('blue', true), const Spacer(), _panel('yellow', false)])),
              const SizedBox(height: 10),
              _statusPill(),
            ]),
          ),
        );
      }),
    );
  }

  Widget _board() {
    final active = c.colors.isEmpty ? kAllColors : c.colors;
    final painter = BoardPainter(
      tokens: c.display,
      active: active,
      movable: c.movable,
      current: c.current,
      names: const {},
      pulse: _pulse,
    );
    _painter = painter;
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(colors: [Color(0xFFFFD86B), Color(0xFFE59A1C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onTapUp: (d) => _onTap(d.localPosition),
              child: CustomPaint(painter: painter),
            ),
          ),
          if (widget.boardOverlay != null) Positioned.fill(child: widget.boardOverlay!),
        ]),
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
    final nameTag = Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: active ? col : Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      constraints: BoxConstraints(maxWidth: size + 50),
      child: Text(
        '${seat.isBot ? '🤖 ' : ''}$label${seat.online ? '' : ' (offline)'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: active && color == 'yellow' ? Colors.black87 : Colors.white),
      ),
    );
    final who = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Stack(clipBehavior: Clip.none, children: [
          avatar,
          if (rank >= 0)
            Positioned(
              right: -6,
              top: -8,
              child: Text(['🥇', '🥈', '🥉', '🏅'][rank], style: const TextStyle(fontSize: 24)),
            ),
        ]),
        nameTag,
      ],
    );
    final diceSize = size * 0.85;
    final dice = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
      child: active
          ? Padding(
              key: const ValueKey('dice'),
              padding: EdgeInsets.only(bottom: 26, left: left ? 10 : 0, right: left ? 0 : 10),
              child: DiceView(
                face: c.diceFace,
                enabled: c.canRoll,
                rolling: c.diceRolling,
                pulse: _pulse,
                onTap: c.roll,
                size: diceSize,
                color: col,
              ),
            )
          : SizedBox(key: const ValueKey('none'), width: diceSize + 10),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: left ? [who, dice] : [dice, who],
    );
  }

  Widget _statusPill() {
    final text = c.statusText;
    if (text.isEmpty) return const SizedBox(height: 34);
    final col = c.current == null ? kGold : playerColor(c.current);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: col, width: 2),
      ),
      child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
}
