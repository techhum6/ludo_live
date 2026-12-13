// Draws the Google Play graphics from the real game widgets:
//   icon-512.png, feature-graphic-1024x500.png and six 1080x1920 phone screenshots.
// Run:  MAKE_STORE=<out dir> flutter test test/make_store_kit_test.dart
// (Windows: uses the Segoe UI Emoji font for emoji.)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_live/core/settings.dart';
import 'package:ludo_live/game_client.dart';
import 'package:ludo_live/ludo/ludo_controller.dart';
import 'package:ludo_live/ludo/ludo_table.dart';
import 'package:ludo_live/ludo_board.dart';
import 'package:ludo_live/screens/home_screen.dart';
import 'package:ludo_live/screens/snakes_screen.dart';
import 'package:ludo_live/ui/common.dart';
import 'package:ludo_live/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'make_icon_test.dart' as icon;

final _out = Platform.environment['MAKE_STORE'];

/* ---------------- fonts and capture ---------------- */

Future<void> _loadFonts() async {
  final flutterRoot = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final mf = '$flutterRoot/bin/cache/artifacts/material_fonts';
  ByteData bytes(String p) => ByteData.sublistView(File(p).readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final f in Directory(mf).listSync().whereType<File>()) {
    final n = f.path.toLowerCase();
    if (n.contains('roboto') && n.endsWith('.ttf') && !n.contains('italic') && !n.contains('condensed') && !n.contains('slab') && !n.contains('mono')) {
      roboto.addFont(Future.value(bytes(f.path)));
    }
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(Future.value(bytes('$mf/materialicons-regular.otf')))).load();
  await (FontLoader('Segoe UI Emoji')..addFont(Future.value(bytes('C:/Windows/Fonts/seguiemj.ttf')))).load();
}

final _theme = ThemeData(
  brightness: Brightness.dark,
  fontFamily: 'Roboto',
  fontFamilyFallback: const ['Segoe UI Emoji'],
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6A4FE0), brightness: Brightness.dark),
  scaffoldBackgroundColor: const Color(0xFF0C0A2E),
);

Future<void> _capture(WidgetTester tester, GlobalKey key, String name, double pixelRatio) async {
  final ro = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final img = await ro.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/* ---------------- a fixed Ludo position for the screenshots ---------------- */

class _DemoTable extends LudoController {
  _DemoTable({
    required List<Seat> seats,
    required Map<String, List<int>> tokens,
    this.cur,
    this.status = '',
    this.movableSet = const {},
    List<String>? colors,
    int dice = 6,
    this.done = const [],
  }) : _seats = seats,
       _colors = colors ?? const ['red', 'green', 'yellow', 'blue'] {
    display = tokens;
    diceFace = dice;
  }

  final List<Seat> _seats;
  final List<String> _colors;
  final String? cur;
  final String status;
  final Set<String> movableSet;
  final List<String> done;

  @override
  List<String> get colors => _colors;
  @override
  String? get current => cur;
  @override
  String get phase => 'move';
  @override
  String? get passReason => null;
  @override
  List<String> get finished => done;
  @override
  bool get isOver => false;
  @override
  List<Seat> get seats => _seats;
  @override
  bool get canRoll => false;
  @override
  Set<String> get movable => movableSet;
  @override
  String get statusText => status;
  @override
  void roll() {}
  @override
  void move(int idx) {}
}

final _friends = [
  Seat(color: 'red', name: 'You', avatar: '🦁', isLocalHuman: true, id: 'me'),
  Seat(color: 'green', name: 'Priya', avatar: '🦊', id: 'p'),
  Seat(color: 'yellow', name: 'Aman', avatar: '🐼', id: 'a'),
  Seat(color: 'blue', name: 'Neha', avatar: '🐰', id: 'n'),
];

const _midGame = {
  'red': [5, 19, -1, 53],
  'green': [-1, 31, 9, -1],
  'yellow': [42, -1, -1, 3],
  'blue': [-1, 24, -1, 56],
};

/* ---------------- illustrated people for the video tiles ---------------- */

/// A friendly cartoon person on camera, standing in for a real video feed.
class _Person {
  const _Person({required this.skin, required this.hair, required this.shirt, required this.wall, this.style = 0, this.glasses = false});
  final Color skin, hair, shirt, wall;
  final int style; // 0 short, 1 long, 2 bun, 3 cap
  final bool glasses;
}

const _people = {
  'red': _Person(skin: Color(0xFFE0A47C), hair: Color(0xFF2B1A12), shirt: Color(0xFFE53935), wall: Color(0xFF5C6BC0), style: 0),
  'green': _Person(skin: Color(0xFFC98B62), hair: Color(0xFF1B1212), shirt: Color(0xFF26A69A), wall: Color(0xFFFFB74D), style: 1),
  'yellow': _Person(skin: Color(0xFFD69A6E), hair: Color(0xFF3B2416), shirt: Color(0xFF3949AB), wall: Color(0xFF81C784), style: 3, glasses: true),
  'blue': _Person(skin: Color(0xFFEDB892), hair: Color(0xFF4A2A1A), shirt: Color(0xFFEC407A), wall: Color(0xFF4FC3F7), style: 2),
};

class _PersonPainter extends CustomPainter {
  _PersonPainter(this.p);
  final _Person p;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final r = Offset.zero & s;
    // the room behind them: a wall, a window glow and a shelf
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(p.wall, Colors.white, .25)!, Color.lerp(p.wall, Colors.black, .25)!],
        ).createShader(r),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * .62, h * .08, w * .32, h * .34), Radius.circular(w * .03)),
      Paint()
        ..color = Colors.white.withValues(alpha: .35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .03),
    );
    c.drawRect(Rect.fromLTWH(0, h * .3, w * .3, h * .025), Paint()..color = Colors.black.withValues(alpha: .18));
    final skinDark = Color.lerp(p.skin, Colors.black, .18)!;
    final head = Offset(w * .5, h * .46);
    final hr = Size(w * .2, h * .245);
    // long hair falls behind the shoulders
    if (p.style == 1) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: head + Offset(0, h * .14), width: hr.width * 2.5, height: hr.height * 2.4), Radius.circular(w * .18)),
        Paint()..color = p.hair,
      );
    }
    // shoulders and neck
    c.drawOval(Rect.fromCenter(center: Offset(w * .5, h * 1.08), width: w * .98, height: h * .62), Paint()..color = p.shirt);
    c.drawRect(Rect.fromCenter(center: Offset(w * .5, h * .72), width: w * .14, height: h * .14), Paint()..color = skinDark);
    c.drawOval(Rect.fromCenter(center: Offset(w * .5, h * .79), width: w * .2, height: h * .07), Paint()..color = skinDark);
    // ears and face
    for (final dx in [-1.0, 1.0]) {
      c.drawOval(Rect.fromCenter(center: head + Offset(dx * hr.width * .98, h * .02), width: w * .07, height: h * .09), Paint()..color = skinDark);
    }
    c.drawOval(Rect.fromCenter(center: head, width: hr.width * 2, height: hr.height * 2), Paint()..color = p.skin);
    // hair on top
    final hairPaint = Paint()..color = p.hair;
    final top = Rect.fromCenter(center: head - Offset(0, hr.height * .28), width: hr.width * 2.12, height: hr.height * 1.6);
    if (p.style == 3) {
      // cap
      final cap = Paint()..color = const Color(0xFFFFCA28);
      c.drawArc(top.inflate(w * .01), math.pi, math.pi, true, cap);
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(head.dx - hr.width * .2, top.center.dy - h * .02, hr.width * 1.5, h * .045), Radius.circular(h * .02)),
        cap,
      );
    } else {
      c.drawArc(top, math.pi, math.pi, true, hairPaint);
      c.drawPath(
        Path()
          ..moveTo(top.left, top.center.dy)
          ..quadraticBezierTo(head.dx - hr.width * .3, top.center.dy + h * .07, head.dx + hr.width * .4, top.center.dy - h * .01)
          ..lineTo(top.right, top.center.dy)
          ..close(),
        hairPaint,
      );
      if (p.style == 2) c.drawCircle(Offset(head.dx, top.top - h * .01), w * .075, hairPaint);
    }
    // face
    final ink = Paint()..color = const Color(0xFF2A1A12);
    for (final dx in [-1.0, 1.0]) {
      final e = head + Offset(dx * hr.width * .38, h * .015);
      c.drawOval(Rect.fromCenter(center: e, width: w * .045, height: h * .055), ink);
      c.drawCircle(e + Offset(-w * .008, -h * .012), w * .009, Paint()..color = Colors.white);
      c.drawLine(
        e + Offset(-w * .035, -h * .055),
        e + Offset(w * .03, -h * .062),
        ink
          ..strokeWidth = w * .018
          ..strokeCap = StrokeCap.round,
      );
      c.drawCircle(head + Offset(dx * hr.width * .58, h * .08), w * .03, Paint()..color = const Color(0xFFFF7A7A).withValues(alpha: .35));
      if (p.glasses) {
        c.drawCircle(
          e,
          w * .052,
          Paint()
            ..color = const Color(0xFF1A1A1A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * .012,
        );
      }
    }
    if (p.glasses) c.drawLine(head + Offset(-hr.width * .14, h * .01), head + Offset(hr.width * .14, h * .01), ink..strokeWidth = w * .012);
    // big smile
    final mouth = Rect.fromCenter(center: head + Offset(0, h * .1), width: hr.width * .75, height: h * .085);
    c.drawArc(mouth, 0, math.pi, true, Paint()..color = const Color(0xFF7A1F1F));
    c.drawArc(Rect.fromLTWH(mouth.left + mouth.width * .1, mouth.top, mouth.width * .8, mouth.height * .45), 0, math.pi, true, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _PersonPainter old) => false;
}

/// Looks like the game's call tile: camera picture (or avatar), mic state, speaking glow.
class _CallTile extends StatelessWidget {
  const _CallTile({required this.color, this.person, this.avatar, this.isTurn = false, this.mic = true, this.speaking = false});
  final String color;
  final _Person? person;
  final String? avatar;
  final bool isTurn, mic, speaking;

  @override
  Widget build(BuildContext context) {
    final col = playerColor(color);
    return LayoutBuilder(
      builder: (context, box) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Color.lerp(col, Colors.white, .3)!, col], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isTurn || speaking ? Colors.white : Colors.white54, width: isTurn || speaking ? 4 : 2.5),
          boxShadow: [
            const BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 3)),
            if (isTurn) BoxShadow(color: col.withValues(alpha: 0.8), blurRadius: 16, spreadRadius: 2),
            if (speaking) const BoxShadow(color: Color(0xFF69F0AE), blurRadius: 18, spreadRadius: 4),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (person != null)
              CustomPaint(painter: _PersonPainter(person!))
            else
              Center(
                child: Text(avatar ?? '🙂', style: TextStyle(fontSize: box.maxWidth * .46)),
              ),
            Positioned(
              left: 4,
              bottom: 4,
              child: CircleAvatar(
                radius: 10,
                backgroundColor: speaking ? const Color(0xFF00C853) : Colors.black54,
                child: Icon(mic ? (speaking ? Icons.graphic_eq : Icons.mic) : Icons.mic_off, size: 13, color: mic ? Colors.white : const Color(0xFFFF8A80)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- the online room, as the game draws it ---------------- */

Widget _mediaButton(IconData icon, bool on) => Container(
  width: 54,
  height: 54,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: on ? Colors.white24 : const Color(0xFFE74C3C),
    border: Border.all(color: Colors.white30, width: 2),
  ),
  child: Icon(icon, color: Colors.white),
);

Widget _room({required LudoController table, required AvatarBuilder tiles, Widget? overlay, Widget? sheet, int unread = 0}) => Scaffold(
  body: GameBackground(
    child: SafeArea(
      child: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    RoundIconButton(icon: Icons.logout, onTap: () {}),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(20)),
                      child: const Row(
                        children: [
                          Text(
                            'Room K7P3X',
                            style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.5),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.copy, size: 16, color: Colors.white70),
                        ],
                      ),
                    ),
                    const Spacer(),
                    RoundIconButton(icon: Icons.chat_bubble, onTap: () {}, badge: unread),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: LudoTable(controller: table, avatarSize: 74, avatarBuilder: tiles, boardOverlay: overlay),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _mediaButton(Icons.mic, true),
                    const SizedBox(width: 14),
                    _mediaButton(Icons.videocam, true),
                    const SizedBox(width: 14),
                    _mediaButton(Icons.cameraswitch, true),
                  ],
                ),
              ),
            ],
          ),
          if (sheet != null) Positioned(left: 0, right: 0, bottom: 0, child: sheet),
        ],
      ),
    ),
  ),
);

/* ---------------- the marketing frame around each screen ---------------- */

const _appSize = Size(412, 800);

class _Shot extends StatelessWidget {
  const _Shot({required this.title, required this.subtitle, required this.bg, required this.screen, this.badge});
  final String title, subtitle;
  final List<Color> bg;
  final Widget screen;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: bg),
        ),
        child: Stack(
          children: [
            // soft light behind the phone
            Positioned(
              left: -60,
              right: -60,
              top: 170,
              height: 520,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: RadialGradient(colors: [Colors.white.withValues(alpha: .28), Colors.white.withValues(alpha: 0)])),
              ),
            ),
            Column(
              children: [
                const SizedBox(height: 22),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1.5),
                    ),
                  ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FittedBox(child: OutlinedTitle(title, size: 38)),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF101014),
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(color: const Color(0xFF55556A), width: 2),
                        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 14))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(27),
                        child: FittedBox(
                          child: SizedBox.fromSize(
                            size: _appSize,
                            child: MediaQuery(
                              data: MediaQueryData(size: _appSize, padding: const EdgeInsets.only(top: 22), devicePixelRatio: 3),
                              child: screen,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- the tests ---------------- */

const _shotPixels = Size(1080, 1920);
const _shotRatio = 1080 / 412;

Future<void> _shot(WidgetTester tester, String name, Widget Function() build, {Future<void> Function(WidgetTester)? play}) async {
  tester.view.physicalSize = _shotPixels;
  tester.view.devicePixelRatio = _shotRatio;
  final key = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme,
      home: RepaintBoundary(key: key, child: build()),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  if (play != null) await play(tester);
  await _capture(tester, key, name, _shotRatio);
  // Unmount, letting the game's own timers finish.
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  setUpAll(() async {
    if (_out == null) return;
    Directory(_out!).createSync(recursive: true);
    SharedPreferences.setMockInitialValues({'name': 'Rahul', 'avatar': '🦁', 'music': false, 'sound': false, 'vibration': false, 'wins': 27, 'played': 41});
    await AppSettings.I.init();
    await _loadFonts();
  });

  final skip = _out == null; // set MAKE_STORE to an output folder

  test('icon 512', () async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..scale(512 / icon.S);
    icon.paintBackground(c);
    icon.paintDice(c);
    final img = await rec.endRecording().toImage(512, 512);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/icon-512.png').writeAsBytesSync(data!.buffer.asUint8List());
  }, skip: skip);

  testWidgets('1 video call', (tester) async {
    await _shot(
      tester,
      'screenshot-1-video-call',
      () => _Shot(
        badge: '● LIVE VIDEO',
        title: 'LUDO + VIDEO CALL',
        subtitle: 'See your friends live while you play',
        bg: const [Color(0xFF3D8BFF), Color(0xFF1B2FA8)],
        screen: _room(
          table: _DemoTable(seats: _friends, tokens: _midGame, cur: 'red', dice: 5, movableSet: {'red:0', 'red:1'}, status: 'Tap a glowing token'),
          tiles: (seat, size, active) => SizedBox(
            width: size,
            height: size,
            child: _CallTile(color: seat.color, person: _people[seat.color], isTurn: active, speaking: seat.color == 'green'),
          ),
        ),
      ),
    );
  }, skip: skip);

  testWidgets('2 voice chat', (tester) async {
    final client = GameClient(serverUrl: '', name: 'Rahul', avatar: '🦁', playerId: 'me');
    client.chat.addAll([
      ChatMsg(text: 'Game started! Priya goes first.', system: true),
      ChatMsg(text: 'Aaj main hi jeetungi 😎', name: 'Priya', color: 'green'),
      ChatMsg(text: 'Dekhte hain! 🎲🎲', name: 'Rahul', color: 'red'),
      ChatMsg(text: '💥 Rahul captured Aman\'s token!', system: true),
      ChatMsg(text: 'Arre yaar!! 😂', name: 'Aman', color: 'yellow'),
      ChatMsg(text: 'Next round pizza party 🍕', name: 'Neha', color: 'blue'),
    ]);
    await _shot(
      tester,
      'screenshot-2-voice-chat',
      () => _Shot(
        badge: '🎙 VOICE CHAT',
        title: 'TALK WHILE YOU PLAY',
        subtitle: 'Voice chat + messages, like sitting together',
        bg: const [Color(0xFF16C784), Color(0xFF0B6B47)],
        screen: _room(
          unread: 0,
          table: _DemoTable(seats: _friends, tokens: _midGame, cur: 'green', dice: 6, status: 'Priya is moving…'),
          tiles: (seat, size, active) => SizedBox(
            width: size,
            height: size,
            child: _CallTile(
              color: seat.color,
              avatar: seat.avatar,
              isTurn: active,
              speaking: seat.color == 'green' || seat.color == 'red',
              mic: seat.color != 'blue',
            ),
          ),
          sheet: Container(
            height: 300,
            decoration: const BoxDecoration(
              color: Color(0xFF2E1D86),
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 20)],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: ChatPanel(client: client),
            ),
          ),
        ),
      ),
    );
    client.dispose();
  }, skip: skip);

  testWidgets('3 friends room', (tester) async {
    Widget lobby() => Container(
      color: Colors.black.withValues(alpha: 0.6),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'SHARE THIS CODE',
            style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800),
          ),
          const OutlinedTitle('K7P3X', size: 40),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final s in _friends)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 62,
                      height: 62,
                      child: _CallTile(color: s.color, person: _people[s.color]),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${s.id == 'me' ? '👑 ' : ''}${s.name}',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Players 4/4',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 200,
            child: GlossyButton(label: 'START GAME', height: 50, fontSize: 18, onTap: () {}),
          ),
        ],
      ),
    );
    await _shot(
      tester,
      'screenshot-3-play-with-friends',
      () => _Shot(
        badge: '👫 2–4 PLAYERS',
        title: 'PLAY WITH FRIENDS',
        subtitle: 'Create a room, share the code, play anywhere',
        bg: const [Color(0xFFFF9A3C), Color(0xFFC2410C)],
        screen: _room(
          table: _DemoTable(
            seats: const [],
            colors: const [],
            tokens: {
              for (final c in kAllColors) c: [-1, -1, -1, -1],
            },
          ),
          tiles: (seat, size, active) => null,
          overlay: lobby(),
        ),
      ),
    );
  }, skip: skip);

  testWidgets('4 game modes', (tester) async {
    await _shot(
      tester,
      'screenshot-4-game-modes',
      () => const _Shot(
        title: '4 FUN WAYS TO PLAY',
        subtitle: 'Online · vs Computer · Pass & Play · Snake Ludo',
        bg: [Color(0xFF8B5CF6), Color(0xFF4C1D95)],
        screen: HomeScreen(),
      ),
    );
  }, skip: skip);

  testWidgets('5 snake ludo', (tester) async {
    final seats = [
      Seat(color: 'red', name: 'Aarav', avatar: '🐯', isBot: true),
      Seat(color: 'green', name: 'Diya', avatar: '🐸', isBot: true),
      Seat(color: 'yellow', name: 'Kabir', avatar: '🐵', isBot: true),
      Seat(color: 'blue', name: 'Meera', avatar: '🐱', isBot: true),
    ];
    await _shot(
      tester,
      'screenshot-5-snake-ludo',
      () => _Shot(
        badge: '🐍 BONUS GAME',
        title: 'SNAKE LUDO',
        subtitle: 'Climb the ladders, dodge the snakes!',
        bg: const [Color(0xFFFF5FA2), Color(0xFF9D174D)],
        screen: SnakesScreen(seats: seats),
      ),
      // Let the computer players race up the board for a while.
      play: (t) async {
        for (var i = 0; i < 700; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      },
    );
  }, skip: skip);

  testWidgets('6 celebrate', (tester) async {
    final table = _DemoTable(
      seats: _friends,
      tokens: const {
        'red': [56, 56, 56, 56],
        'green': [50, 31, 56, -1],
        'yellow': [42, 12, -1, 56],
        'blue': [-1, 24, 47, 56],
      },
      done: const ['red'],
      status: '🏆 You win!',
    );
    await _shot(
      tester,
      'screenshot-6-celebrate',
      () => _Shot(
        title: 'WIN & CELEBRATE!',
        subtitle: 'Fireworks for every victory 🎉',
        bg: const [Color(0xFFFFC93C), Color(0xFFD97706)],
        screen: Scaffold(
          body: GameBackground(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 60, 8, 0),
                child: LudoTable(controller: table),
              ),
            ),
          ),
        ),
      ),
      play: (t) async {
        table.celebrate('red', big: true);
        for (var i = 0; i < 14; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      },
    );
  }, skip: skip);

  testWidgets('feature graphic', (tester) async {
    tester.view.physicalSize = const Size(1024, 500);
    tester.view.devicePixelRatio = 2;
    final key = GlobalKey();
    final pulse = const AlwaysStoppedAnimation(0.0);
    Widget tile(String color, double size, {bool speaking = false}) => SizedBox(
      width: size,
      height: size,
      child: _CallTile(color: color, person: _people[color], speaking: speaking),
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme,
        home: RepaintBoundary(
          key: key,
          child: Material(
            type: MaterialType.transparency,
            child: GameBackground(
              child: Stack(
                children: [
                  // the board, tilted, on the right
                  Positioned(
                    right: 18,
                    top: 22,
                    width: 230,
                    height: 230,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0014)
                        ..rotateX(0.55)
                        ..rotateZ(-0.12),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF9A9A9A),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 22, offset: Offset(0, 12))],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: ColoredBox(
                            color: Colors.white,
                            child: CustomPaint(
                              painter: BoardPainter(tokens: _midGame, active: kAllColors, movable: const {}, current: null, names: const {}, pulse: pulse),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // friends on camera around the board
                  Positioned(right: 206, top: 12, child: tile('green', 58, speaking: true)),
                  Positioned(right: 10, top: 10, child: tile('red', 54)),
                  Positioned(right: 206, top: 176, child: tile('blue', 56)),
                  Positioned(right: 10, top: 172, child: tile('yellow', 58)),
                  // title and the promise
                  Positioned(
                    left: 22,
                    top: 0,
                    bottom: 0,
                    width: 236,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const OutlinedTitle('LUDO', size: 46),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [Color(0xFF7CD3FF), Color(0xFF2B7BF0)]),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Text(
                                'LIVE',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 3),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Play Ludo with friends\non a live video call',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            height: 1.15,
                            shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final t in ['📹 Video call', '🎙 Voice chat', '🐍 Snake Ludo'])
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .16),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white30),
                                ),
                                child: Text(
                                  t,
                                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await _capture(tester, key, 'feature-graphic-1024x500', 2);
  }, skip: skip);
}
