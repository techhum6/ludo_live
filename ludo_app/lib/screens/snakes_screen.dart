import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/settings.dart';
import '../ludo/ludo_controller.dart';
import '../ludo_board.dart';
import '../snakes/snakes_game.dart';
import '../ui/common.dart';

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
                        const OutlinedTitle('SNAKES & LADDERS', size: 22),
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
                  const SizedBox(height: 10),
                  _players(),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final size = math.min(box.maxWidth - 20, box.maxHeight - 10);
                        return Center(
                          child: Container(
                            width: size,
                            height: size,
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: const LinearGradient(colors: [Color(0xFFFFD86B), Color(0xFFE59A1C)]),
                              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 8))],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CustomPaint(painter: SnakesBoardPainter(_g, _pulse)),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  _diceBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _players() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final s in _g.seats)
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, __) {
                final active = _g.current == s.color && _g.phase != 'over';
                final glow = active ? 0.5 + 0.5 * math.sin(_pulse.value * 2 * math.pi) : 0.0;
                final p = _g.pos[s.color]!;
                final multi = _g.seats.where((x) => x.isLocalHuman).length > 1;
                return Column(
                  children: [
                    AvatarBadge(avatar: s.avatar, color: playerColor(s.color), size: 50, glow: glow),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      constraints: const BoxConstraints(maxWidth: 86),
                      decoration: BoxDecoration(color: active ? playerColor(s.color) : Colors.black38, borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        s.isLocalHuman && !multi ? 'You' : s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: active && s.color == 'yellow' ? Colors.black87 : Colors.white,
                        ),
                      ),
                    ),
                    Text(
                      p == 0 ? 'Start' : 'Square $p',
                      style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w700),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _diceBar() {
    final col = playerColor(_g.current);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: col, width: 2),
              ),
              child: Text(
                _g.statusText,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 14),
          DiceView(face: _g.diceFace, enabled: _g.canRoll, rolling: _g.diceRolling, pulse: _pulse, onTap: _g.roll, size: 70, color: col),
        ],
      ),
    );
  }
}
