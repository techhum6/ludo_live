import 'package:flutter/material.dart';

import '../core/ads.dart';
import '../core/settings.dart';
import '../ludo/ludo_controller.dart';
import '../ludo/ludo_table.dart';
import '../ludo_board.dart';
import '../ui/common.dart';

/// Offline Ludo: vs computer or pass & play.
class LudoGameScreen extends StatefulWidget {
  const LudoGameScreen({super.key, required this.seats});
  final List<Seat> seats;

  @override
  State<LudoGameScreen> createState() => _LudoGameScreenState();
}

class _LudoGameScreenState extends State<LudoGameScreen> {
  late LocalLudoController _c;

  @override
  void initState() {
    super.initState();
    Ads.enterGame();
    _newGame();
  }

  void _newGame() {
    _c = LocalLudoController(widget.seats)..onGameOver = _gameOver;
  }

  Future<void> _gameOver() async {
    // Let the table's fireworks play before the results card covers them.
    await Future<void>.delayed(const Duration(milliseconds: 3200));
    if (!mounted) return;
    final ranking = <RankEntry>[
      for (final col in _c.finished)
        if (_c.seatOf(col) case final s?)
          (name: s.name, avatar: s.avatar, color: playerColor(col), isYou: s.isLocalHuman && widget.seats.any((x) => x.isBot)),
    ];
    final r = await showWinnerDialog(context, ranking);
    if (!mounted) return;
    await Ads.afterGame(); // between games only
    if (!mounted) return;
    if (r == 'again') {
      setState(() {
        _c.dispose();
        _newGame();
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    Ads.leaveGame();
    _c.dispose();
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
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    children: [
                      RoundIconButton(icon: Icons.pause, onTap: _exit),
                      const Spacer(),
                      const OutlinedTitle('LUDO', size: 30),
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
                    child: LudoTable(key: ObjectKey(_c), controller: _c),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
