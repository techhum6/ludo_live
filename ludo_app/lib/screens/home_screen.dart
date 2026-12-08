import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/settings.dart';
import '../lobby_screen.dart';
import '../ludo/ludo_controller.dart';
import '../ludo_board.dart';
import '../ui/common.dart';
import 'ludo_game_screen.dart';
import 'snakes_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void initState() {
    super.initState();
    Sfx.startMusic();
    AppSettings.I.wakeServer(); // so Play Online is ready by the time it's tapped
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Future<void> _ensureName() async {
    if (AppSettings.I.name.trim().isEmpty) await showProfileDialog(context);
  }

  Future<void> _start(String game, bool vsComputer) async {
    await _ensureName();
    if (!mounted) return;
    final seats = await showSetupDialog(context, game: game, vsComputer: vsComputer);
    if (seats == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => game == 'ludo' ? LudoGameScreen(seats: seats) : SnakesScreen(seats: seats),
      ),
    );
  }

  Future<void> _online() async {
    await _ensureName();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LobbyScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: AppSettings.I,
            builder: (context, _) {
              final s = AppSettings.I;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => showProfileDialog(context),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
                            decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(30)),
                            child: Row(
                              children: [
                                AvatarBadge(avatar: s.avatar, size: 44),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.displayName,
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white),
                                    ),
                                    Text(
                                      '🏆 ${s.wins} wins · ${s.played} played',
                                      style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        RoundIconButton(icon: Icons.settings, onTap: () => showSettingsDialog(context)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(
                            children: [
                              AnimatedBuilder(
                                animation: _float,
                                builder: (_, child) => Transform.translate(offset: Offset(0, 6 * math.sin(_float.value * 2 * math.pi)), child: child),
                                child: const _Logo(),
                              ),
                              const SizedBox(height: 30),
                              GlossyButton(
                                label: 'VS COMPUTER',
                                subtitle: 'Beat the smart bots',
                                icon: '🤖',
                                color: const Color(0xFF27AE60),
                                onTap: () => _start('ludo', true),
                              ),
                              const SizedBox(height: 14),
                              GlossyButton(
                                label: 'PASS & PLAY',
                                subtitle: 'Friends on one phone',
                                icon: '👫',
                                color: const Color(0xFFF39C12),
                                onTap: () => _start('ludo', false),
                              ),
                              const SizedBox(height: 14),
                              GlossyButton(
                                label: 'PLAY ONLINE',
                                subtitle: 'With voice & video chat',
                                icon: '📹',
                                color: const Color(0xFF2E86DE),
                                onTap: _online,
                              ),
                              const SizedBox(height: 14),
                              GlossyButton(
                                label: 'SNAKES & LADDERS',
                                subtitle: 'Climb up, slide down!',
                                icon: '🐍',
                                color: const Color(0xFFD63384),
                                onTap: () => _start('snakes', true),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final c in kAllColors)
              Container(
                width: 18,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: kColorValues[c],
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const OutlinedTitle('LUDO', size: 72),
        const SizedBox(height: 2),
        const OutlinedTitle('LIVE', size: 34, colors: [Colors.white, Color(0xFF9EE7FF), Color(0xFF3FA9F5)]),
      ],
    );
  }
}

/* ---------------- game setup ---------------- */

/// Asks for player count (and colour / opponents). Returns the seats, or null if cancelled.
Future<List<Seat>?> showSetupDialog(BuildContext context, {required String game, required bool vsComputer}) {
  var count = vsComputer ? 4 : 2;
  var myColor = 'red';
  var computer = vsComputer;
  return showGameDialog<List<Seat>>(
    context,
    title: game == 'ludo' ? (vsComputer ? 'VS COMPUTER' : 'PASS & PLAY') : 'SNAKES & LADDERS',
    child: StatefulBuilder(
      builder: (ctx, setState) {
        Widget choice(String label, bool selected, VoidCallback onTap) => Expanded(
          child: GestureDetector(
            onTap: () {
              Sfx.play(Snd.click);
              onTap();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? kGold : Colors.black26,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2),
              ),
              child: Text(
                label,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: selected ? const Color(0xFF3A1A00) : Colors.white),
              ),
            ),
          ),
        );
        const label = TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 14);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (game == 'snakes') ...[
              const Text('MODE', style: label),
              const SizedBox(height: 6),
              Row(
                children: [
                  choice('🤖 Computer', computer, () => setState(() => computer = true)),
                  choice('👫 Friends', !computer, () => setState(() => computer = false)),
                ],
              ),
              const SizedBox(height: 14),
            ],
            const Text('PLAYERS', style: label),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final n in [2, 3, 4]) choice('$n', count == n, () => setState(() => count = n)),
              ],
            ),
            if (game == 'ludo' && computer) ...[
              const SizedBox(height: 14),
              const Text('YOUR COLOUR', style: label),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final c in kAllColors)
                    GestureDetector(
                      onTap: () {
                        Sfx.play(Snd.click);
                        setState(() => myColor = c);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: myColor == c ? 54 : 44,
                        height: myColor == c ? 54 : 44,
                        decoration: BoxDecoration(
                          color: kColorValues[c],
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: myColor == c ? 4 : 2),
                          boxShadow: myColor == c ? [BoxShadow(color: kColorValues[c]!, blurRadius: 14)] : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            GlossyButton(
              label: 'START',
              height: 58,
              onTap: () => Navigator.pop(ctx, buildSeats(count: count, vsComputer: computer, myColor: myColor)),
            ),
          ],
        );
      },
    ),
  );
}

/// Picks colours in clockwise order and fills seats with you, bots or friends.
List<Seat> buildSeats({required int count, required bool vsComputer, String myColor = 'red'}) {
  final rng = math.Random();
  final s = AppSettings.I;
  if (vsComputer) {
    final start = kAllColors.indexOf(myColor);
    final rotated = [for (var i = 0; i < 4; i++) kAllColors[(start + i) % 4]];
    final picked = switch (count) {
      2 => [rotated[0], rotated[2]],
      3 => [rotated[0], rotated[1], rotated[2]],
      _ => rotated,
    };
    final names = List.of(kBotNames)..shuffle(rng);
    final avatars = List.of(kAvatars.where((a) => a != s.avatar))..shuffle(rng);
    var b = 0;
    final seats = [
      for (final c in picked)
        c == myColor
            ? Seat(color: c, name: s.displayName, avatar: s.avatar, isLocalHuman: true)
            : Seat(color: c, name: names[b], avatar: avatars[b++], isBot: true),
    ];
    seats.sort((a, b) => kAllColors.indexOf(a.color).compareTo(kAllColors.indexOf(b.color)));
    return seats;
  }
  final colors = switch (count) {
    2 => ['red', 'yellow'],
    3 => ['red', 'green', 'yellow'],
    _ => kAllColors,
  };
  final avatars = List.of(kAvatars.where((a) => a != s.avatar))..shuffle(rng);
  return [
    for (var i = 0; i < colors.length; i++)
      Seat(color: colors[i], name: i == 0 ? s.displayName : 'Player ${i + 1}', avatar: i == 0 ? s.avatar : avatars[i], isLocalHuman: true),
  ];
}
