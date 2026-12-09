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
              return LayoutBuilder(
                builder: (context, box) {
                  final heroH = (box.maxHeight * 0.34).clamp(200.0, 340.0);
                  return Column(
                    children: [
                      _topBar(s),
                      SizedBox(
                        height: heroH,
                        child: _Hero(float: _float),
                      ),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: Column(
                                children: [
                                  _ModeTile(
                                    title: 'PLAY ONLINE',
                                    subtitle: 'Friends anywhere · voice & video',
                                    icon: '📹',
                                    colors: const [Color(0xFF4FB3FF), Color(0xFF1E5FD8)],
                                    live: true,
                                    height: 96,
                                    float: _float,
                                    onTap: _online,
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _ModeTile(
                                          title: 'VS COMPUTER',
                                          subtitle: 'Beat smart bots',
                                          icon: '🤖',
                                          colors: const [Color(0xFF52D273), Color(0xFF168A3E)],
                                          float: _float,
                                          onTap: () => _start('ludo', true),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _ModeTile(
                                          title: 'PASS & PLAY',
                                          subtitle: 'One phone, friends',
                                          icon: '👫',
                                          colors: const [Color(0xFFFFC24B), Color(0xFFE5770F)],
                                          float: _float,
                                          onTap: () => _start('ludo', false),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _ModeTile(
                                    title: 'SNAKE LUDO',
                                    subtitle: 'Climb ladders, dodge snakes!',
                                    icon: '🐍',
                                    colors: const [Color(0xFFFF6FA8), Color(0xFFB4246E)],
                                    height: 88,
                                    float: _float,
                                    onTap: () => _start('snakes', true),
                                  ),
                                  const SizedBox(height: 14),
                                  _stats(s),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _topBar(AppSettings s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              Sfx.play(Snd.click);
              showProfileDialog(context);
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.05)]),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              ),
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
                      const Text(
                        'Tap to edit profile',
                        style: TextStyle(fontSize: 11, color: Colors.white60, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_rounded, size: 16, color: Colors.white60),
                ],
              ),
            ),
          ),
          const Spacer(),
          RoundIconButton(icon: Icons.settings_rounded, onTap: () => showSettingsDialog(context)),
        ],
      ),
    );
  }

  Widget _stats(AppSettings s) {
    final rate = s.played == 0 ? '–' : '${(s.wins * 100 / s.played).round()}%';
    Widget cell(String icon, String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            '$icon $value',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white60, letterSpacing: 0.5),
          ),
        ],
      ),
    );
    Widget divider() => Container(width: 1, height: 30, color: Colors.white24);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(children: [cell('🏆', '${s.wins}', 'WINS'), divider(), cell('🎲', '${s.played}', 'PLAYED'), divider(), cell('⭐', rate, 'WIN RATE')]),
    );
  }
}

/* ---------------- hero: logo over a tilted board ---------------- */

const _kDemoTokens = {
  'red': [-1, -1, 9, -1],
  'green': [-1, 4, -1, -1],
  'yellow': [-1, -1, -1, 30],
  'blue': [-1, -1, 20, -1],
};

class _Hero extends StatelessWidget {
  const _Hero({required this.float});
  final Animation<double> float;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight;
        final boardW = math.min(box.maxWidth * 0.66, h * 1.0);
        return AnimatedBuilder(
          animation: float,
          builder: (context, _) {
            final w = math.sin(float.value * 2 * math.pi);
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // soft spotlight
                Container(
                  width: boardW * 1.5,
                  height: h,
                  decoration: BoxDecoration(gradient: RadialGradient(colors: [const Color(0xFF8E6BFF).withValues(alpha: 0.45), Colors.transparent])),
                ),
                // board lying on a table, gently bobbing
                Positioned(
                  // Tilted, the board looks about half as tall as it is: centre it low so the logo sits above it.
                  top: h * 0.7 - boardW / 2 + 4 * w,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0016)
                      ..rotateX(0.95)
                      ..rotateZ(0.12 * w * 0.3),
                    child: Container(
                      width: boardW,
                      height: boardW,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF9A9A9A),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 30, offset: Offset(0, 24))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: CustomPaint(
                          painter: BoardPainter(
                            tokens: _kDemoTokens,
                            active: kAllColors,
                            movable: const {},
                            current: null,
                            names: const {},
                            pulse: const AlwaysStoppedAnimation(0),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // logo
                Positioned(
                  top: h * 0.0 - 3 * w,
                  child: const Column(children: [OutlinedTitle('LUDO', size: 64), _LivePill()]),
                ),
                // dice tumbling beside the logo
                Positioned(
                  right: box.maxWidth * 0.08,
                  top: h * 0.12 + 10 * w,
                  child: Transform.rotate(
                    angle: 0.35 + 0.15 * w,
                    child: DiceView(face: 6, enabled: false, rolling: false, pulse: float, onTap: () {}, size: 46),
                  ),
                ),
                Positioned(
                  left: box.maxWidth * 0.09,
                  top: h * 0.3 - 8 * w,
                  child: Transform.rotate(
                    angle: -0.4 - 0.1 * w,
                    child: DiceView(face: 3, enabled: false, rolling: false, pulse: float, onTap: () {}, size: 36),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF6FD3FF), Color(0xFF2A7BEA)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: const Text(
        'LIVE',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 4, height: 1.1),
      ),
    );
  }
}

/* ---------------- mode tiles ---------------- */

class _ModeTile extends StatefulWidget {
  const _ModeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.onTap,
    required this.float,
    this.height = 118,
    this.live = false,
  });

  final String title, subtitle, icon;
  final List<Color> colors;
  final VoidCallback onTap;
  final Animation<double> float;
  final double height;
  final bool live;

  @override
  State<_ModeTile> createState() => _ModeTileState();
}

class _ModeTileState extends State<_ModeTile> {
  bool _down = false;

  /// Small tiles: icon in the middle, title and subtitle centred under it.
  Widget _centred(Color dark) => Positioned.fill(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(widget.icon, style: const TextStyle(fontSize: 44, height: 1.1)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 0.5,
                shadows: [
                  Shadow(color: dark, offset: const Offset(0, 2), blurRadius: 0),
                  const Shadow(color: Colors.black38, blurRadius: 6),
                ],
              ),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            widget.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide = widget.height < 110;
    final dark = Color.lerp(widget.colors.last, Colors.black, 0.35)!;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        Sfx.play(Snd.click);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.95 : 1,
        duration: const Duration(milliseconds: 90),
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(color: dark, offset: const Offset(0, 5)),
              const BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(0, 9)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: widget.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                    ),
                  ),
                ),
                // diagonal sheen stripes
                Positioned.fill(child: CustomPaint(painter: _SheenPainter())),
                // glossy top half
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: widget.height * 0.45,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.white.withValues(alpha: 0.32), Colors.white.withValues(alpha: 0.0)],
                      ),
                    ),
                  ),
                ),
                if (!wide) _centred(dark),
                // big icon on the right of the wide tiles
                if (wide)
                  Positioned(
                    right: 14,
                    top: 0,
                    bottom: 0,
                    child: Center(child: Text(widget.icon, style: const TextStyle(fontSize: 48))),
                  ),
                if (wide)
                  Positioned(
                    left: 16,
                    right: 80,
                    top: 0,
                    child: SizedBox(
                      height: widget.height,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.live) const _LiveBadge(),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              widget.title,
                              style: TextStyle(
                                fontSize: wide ? 24 : 20,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.5,
                                shadows: [
                                  Shadow(color: dark, offset: const Offset(0, 2), blurRadius: 0),
                                  const Shadow(color: Colors.black38, blurRadius: 6),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                // white rim
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 2),
                      ),
                    ),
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

class _LiveBadge extends StatefulWidget {
  const _LiveBadge();
  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xFFE53935), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _blink,
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 5),
          const Text(
            'LIVE',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}

class _SheenPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 18;
    for (var x = -size.height; x < size.width + size.height; x += 46) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_SheenPainter old) => false;
}

/* ---------------- game setup ---------------- */

/// Asks for player count (and colour / opponents). Returns the seats, or null if cancelled.
Future<List<Seat>?> showSetupDialog(BuildContext context, {required String game, required bool vsComputer}) {
  var count = vsComputer ? 4 : 2;
  var myColor = 'red';
  var computer = vsComputer;
  return showGameDialog<List<Seat>>(
    context,
    title: game == 'ludo' ? (vsComputer ? 'VS COMPUTER' : 'PASS & PLAY') : 'SNAKE LUDO',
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
