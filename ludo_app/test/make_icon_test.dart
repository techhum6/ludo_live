// Draws the app icon layers as 1024x1024 PNGs.
// Run:  MAKE_ICON=<out dir> flutter test test/make_icon_test.dart
// then  python tools/make_icons.py <out dir>   (sizes them into android/app/src/main/res)
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const double S = 1024; // one adaptive-icon layer (108 dp)

const _red = Color(0xFFED1C24), _green = Color(0xFF00A651), _yellow = Color(0xFFFFC814), _blue = Color(0xFF1E9BF0);

/// Background: the four home triangles from the middle of a Ludo board
/// (red left, green top, yellow right, blue bottom), with a soft glow in the middle.
void paintBackground(Canvas c) {
  const ctr = Offset(S / 2, S / 2);
  const tl = Offset(0, 0), tr = Offset(S, 0), br = Offset(S, S), bl = Offset(0, S);
  final tris = <(List<Offset>, Color)>[
    ([tl, ctr, bl], _red),
    ([tl, tr, ctr], _green),
    ([tr, br, ctr], _yellow),
    ([bl, ctr, br], _blue),
  ];
  for (final (pts, col) in tris) {
    final hsl = HSLColor.fromColor(col);
    c.drawPath(
      Path()..addPolygon(pts, true),
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.75,
          colors: [hsl.withLightness((hsl.lightness + 0.14).clamp(0, 1)).toColor(), col, hsl.withLightness(hsl.lightness * 0.7).toColor()],
          stops: const [0, 0.5, 1],
        ).createShader(Rect.fromCenter(center: ctr, width: S, height: S)),
    );
  }
  // thin white seams along the diagonals
  final seam = Paint()
    ..color = Colors.white.withValues(alpha: 0.9)
    ..strokeWidth = 14;
  c.drawLine(tl, br, seam);
  c.drawLine(tr, bl, seam);
  // glow behind the dice
  c.drawCircle(
    const Offset(S / 2, S / 2),
    S * 0.42,
    Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: const Offset(S / 2, S / 2), radius: S * 0.42)),
  );
}

/// A 3D dice seen from a corner: 6 on top, 5 left, 4 right.
/// [mono]: a single-colour silhouette with the pips cut out (Android 13 themed icons).
void paintDice(Canvas c, {bool mono = false}) {
  const s = 236.0; // edge length
  const k = 0.8660254; // cos 30°
  const o = Offset(S / 2, S / 2 + 12); // the front corner, where the three faces meet
  Offset p(double x, double y) => o + Offset(x * s, y * s);
  final top = [p(0, -1), p(k, -0.5), p(0, 0), p(-k, -0.5)];
  final left = [p(-k, -0.5), p(0, 0), p(0, 1), p(-k, 0.5)];
  final right = [p(0, 0), p(k, -0.5), p(k, 0.5), p(0, 1)];
  final hex = [p(0, -1), p(k, -0.5), p(k, 0.5), p(0, 1), p(-k, 0.5), p(-k, -0.5)];

  Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);
  const round = 46.0; // corner rounding, by stroking the outline with round joins

  if (!mono) {
    // shadow on the board
    c.drawOval(
      Rect.fromCenter(center: o + const Offset(18, s * 1.02), width: s * 1.75, height: s * 0.42),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
    );
  }

  c.saveLayer(Rect.fromLTWH(0, 0, S, S), Paint());
  // rounded silhouette
  final body = Paint()
    ..color = mono ? Colors.white : const Color(0xFFB9B6D3)
    ..style = PaintingStyle.fill;
  c.drawPath(poly(hex), body);
  c.drawPath(
    poly(hex),
    Paint()
      ..color = body.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = round
      ..strokeJoin = StrokeJoin.round,
  );

  if (!mono) {
    void face(List<Offset> pts, List<Color> cols, Alignment a, Alignment b) {
      final path = poly(pts);
      final bounds = path.getBounds();
      c.drawPath(path, Paint()..shader = LinearGradient(begin: a, end: b, colors: cols).createShader(bounds));
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(begin: a, end: b, colors: cols).createShader(bounds)
          ..style = PaintingStyle.stroke
          ..strokeWidth = round * 0.62
          ..strokeJoin = StrokeJoin.round,
      );
    }

    face(right, const [Color(0xFFD9D6EC), Color(0xFFB4B0D0)], Alignment.topLeft, Alignment.bottomRight);
    face(left, const [Color(0xFFF1EFFA), Color(0xFFCFCBE4)], Alignment.topRight, Alignment.bottomLeft);
    face(top, const [Colors.white, Color(0xFFF4F2FF)], Alignment.topCenter, Alignment.bottomCenter);
    // soft edges between faces
    final edge = Paint()
      ..color = const Color(0xFF8D88B5).withValues(alpha: 0.35)
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;
    c.drawLine(p(0, 0), p(-k, -0.5), edge);
    c.drawLine(p(0, 0), p(k, -0.5), edge);
    c.drawLine(p(0, 0), p(0, 1), edge);
    // gloss on the upper faces, under the pips
    c.drawPath(
      Path()..addPolygon([p(0, -0.97), p(k * 0.6, -0.68), p(0, -0.4), p(-k * 0.6, -0.68)], true),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
  }

  // Pips: draw in the face's own coordinates (unit square → parallelogram).
  void pips(Offset origin, Offset ax, Offset ay, List<int> cells, {Color? colour}) {
    c.save();
    c.transform(
      Float64List.fromList([ax.dx, ax.dy, 0, 0, ay.dx, ay.dy, 0, 0, 0, 0, 1, 0, origin.dx, origin.dy, 0, 1]),
    );
    const pad = 0.2, cell = (1 - 2 * pad) / 3, r = 0.098;
    for (final i in cells) {
      final ctr = Offset(pad + (i % 3 + 0.5) * cell, pad + (i ~/ 3 + 0.5) * cell);
      if (mono) {
        c.drawCircle(ctr, r, Paint()..blendMode = BlendMode.clear);
      } else {
        c.drawCircle(
          ctr,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.35, -0.35),
              colors: colour == null ? const [Color(0xFF5A5A82), Color(0xFF15152E)] : [colour, Color.lerp(colour, Colors.black, 0.45)!],
            ).createShader(Rect.fromCircle(center: ctr, radius: r)),
        );
        // tiny highlight
        c.drawCircle(ctr + const Offset(-0.03, -0.03), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.35));
      }
    }
    c.restore();
  }

  if (mono) {
    // cut the three edges so the silhouette still reads as a cube
    final cut = Paint()
      ..blendMode = BlendMode.clear
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    c.drawLine(p(0, 0), p(-k, -0.5), cut);
    c.drawLine(p(0, 0), p(k, -0.5), cut);
    c.drawLine(p(0, 0), p(0, 1), cut);
  }

  // top face: corners top(0,-1) → right(k,-0.5) and → left(-k,-0.5)
  pips(p(0, -1), p(k, -0.5) - p(0, -1), p(-k, -0.5) - p(0, -1), const [0, 2, 3, 5, 6, 8], colour: _red);
  // left face: from upper-left corner, x toward front corner, y downward
  pips(p(-k, -0.5), p(0, 0) - p(-k, -0.5), p(-k, 0.5) - p(-k, -0.5), const [0, 2, 4, 6, 8]);
  // right face
  pips(p(0, 0), p(k, -0.5) - p(0, 0), p(0, 1) - p(0, 0), const [0, 2, 6, 8]);
  c.restore();
}

Future<void> _save(String path, void Function(Canvas) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final img = await rec.endRecording().toImage(S.toInt(), S.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  final out = Platform.environment['MAKE_ICON'];
  test('make app icon layers', () async {
    await _save('$out/background.png', paintBackground);
    await _save('$out/foreground.png', paintDice);
    await _save('$out/monochrome.png', (c) => paintDice(c, mono: true));
    await _save('$out/full.png', (c) {
      paintBackground(c);
      paintDice(c);
    });
    expect(math.max(1, 0), 1);
  }, skip: out == null ? 'set MAKE_ICON to an output folder' : false);
}
