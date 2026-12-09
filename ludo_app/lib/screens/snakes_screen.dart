import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/ads.dart';
import '../core/settings.dart';
import '../ludo/ludo_controller.dart';
import '../ludo_board.dart';
import '../snakes/snakes_game.dart';
import '../ui/common.dart';
import '../ui/seat_panel.dart';

class SnakesScreen extends StatefulWidget {
  const SnakesScreen({super.key, required this.seats});
  final List<Seat> seats;

  @override
  State<SnakesScreen> createState() => _SnakesScreenState();
}

class _SnakesScreenState extends State<SnakesScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();
  late SnakesController _g;

  @override
  void initState() {
    super.initState();
    Ads.enterGame();
    _newGame();
  }

  void _newGame() {
    _g = SnakesController(widget.seats)..onGameOver = _gameOver;
  }

  Future<void> _gameOver() async {
    if (!mounted) return;
    final vsBots = widget.seats.any((s) => s.isBot);
    final ranking = <RankEntry>[
      for (final s in _g.ranking()) (name: s.name, avatar: s.avatar, color: playerColor(s.color), isYou: s.isLocalHuman && vsBots),
    ];
    final r = await showWinnerDialog(context, ranking);
    if (!mounted) return;
    await Ads.afterGame(); // between games only
    if (!mounted) return;
    if (r == 'again') {
      setState(() {
        _g.dispose();
        _newGame();
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    Ads.leaveGame();
    _pulse.dispose();
    _g.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    if (await confirmExit(context) && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        body: GameBackground(
          child: SafeArea(
            child: ListenableBuilder(
              listenable: _g,
              builder: (context, _) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Row(
                      children: [
                        RoundIconButton(icon: Icons.pause, onTap: _exit),
                        const Spacer(),
                        const OutlinedTitle('SNAKE LUDO', size: 26),
                        const Spacer(),
                        ListenableBuilder(
                          listenable: AppSettings.I,
                          builder: (_, __) => RoundIconButton(
                            icon: AppSettings.I.sound ? Icons.volume_up : Icons.volume_off,
                            onTap: () => AppSettings.I.update(sound: !AppSettings.I.sound),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: LayoutBuilder(
                        builder: (context, box) {
                          const avatar = 60.0;
                          const panelH = avatar + 30;
                          final size = math.min(box.maxWidth - 16, box.maxHeight - panelH * 2 - 70).clamp(200.0, 900.0);
                          return Center(
                            child: SizedBox(
                              width: size,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    height: panelH,
                                    child: Row(children: [_seat('red', true), const Spacer(), _seat('green', false)]),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: size,
                                    height: size,
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      color: Colors.white,
                                      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 8))],
                                    ),
                                    // Not clipped: pins on the top row stand taller than their square.
                                    child: CustomPaint(painter: SnakesBoardPainter(_g, _pulse)),
                                  ),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    height: panelH,
                                    child: Row(children: [_seat('blue', true), const Spacer(), _seat('yellow', false)]),
                                  ),
                                  const SizedBox(height: 10),
                                  StatusPill(text: _g.statusText, color: playerColor(_g.current)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One player's corner: avatar, name, the square they're on, and their own dice tray.
  Widget _seat(String color, bool left) {
    final s = _g.seats.where((x) => x.color == color).firstOrNull;
    if (s == null) return const SizedBox(width: 10);
    final active = _g.current == color && _g.phase != 'over';
    final col = playerColor(color);
    final multi = _g.seats.where((x) => x.isLocalHuman).length > 1;
    final p = _g.pos[color]!;
    return SeatPanel(
      avatar: AnimatedBuilder(
        animation: _pulse,
        builder: (_, __) =>
            AvatarBadge(avatar: s.avatar, color: col, size: 60, glow: active ? 0.5 + 0.5 * math.sin(_pulse.value * 2 * math.pi) : 0.0),
      ),
      label: '${s.isBot ? '🤖 ' : ''}${s.isLocalHuman && !multi ? 'You' : s.name}',
      color: col,
      active: active,
      canRoll: _g.canRoll,
      diceFace: _g.diceFace,
      diceRolling: _g.diceRolling,
      onRoll: _g.roll,
      pulse: _pulse,
      left: left,
      rank: _g.winner == color ? 0 : -1,
      tag: p == 0 ? 'START' : '$p',
    );
  }
}
