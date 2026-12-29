import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A color set for the cards, the wallpapers and the widget.
/// `VerseWidget.swift` repeats these colors. Change both together.
class VerseCardTheme {
  const VerseCardTheme({
    required this.id,
    required this.name,
    required this.meaning,
    required this.top,
    required this.bottom,
    required this.ink,
    required this.accent,
  });

  final String id;
  final String name;

  /// What the color stands for, shown under the color choices.
  final String meaning;
  final Color top;
  final Color bottom;
  final Color ink;
  final Color accent;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [top, bottom],
  );
}

/// Colors of Hindu worship and festivals.
/// Dark and light take turns, so neighboring cards contrast.
const verseCardThemes = <VerseCardTheme>[
  VerseCardTheme(
    id: 'saffron',
    name: 'Saffron',
    meaning: 'renunciation and the sacred fire',
    top: Color(0xFFB5390A),
    bottom: Color(0xFF86270A),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFFFE9C9),
  ),
  VerseCardTheme(
    id: 'turmeric',
    name: 'Turmeric',
    meaning: 'blessings and new beginnings',
    top: Color(0xFFFFD46B),
    bottom: Color(0xFFF0B33C),
    ink: Color(0xFF2E1A02),
    accent: Color(0xFF4A2A02),
  ),
  VerseCardTheme(
    id: 'peacock',
    name: 'Peacock',
    meaning: 'Krishna',
    top: Color(0xFF0E5A78),
    bottom: Color(0xFF093C55),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFCDEFFF),
  ),
  VerseCardTheme(
    id: 'jasmine',
    name: 'Jasmine',
    meaning: 'purity and peace',
    top: Color(0xFFFFFFFF),
    bottom: Color(0xFFFFF3DE),
    ink: Color(0xFF2A1A12),
    accent: Color(0xFF7A3405),
  ),
  VerseCardTheme(
    id: 'kumkum',
    name: 'Kumkum',
    meaning: 'Shakti and celebration',
    top: Color(0xFFA3201F),
    bottom: Color(0xFF701212),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFFFDFC2),
  ),
  VerseCardTheme(
    id: 'lotus',
    name: 'Lotus',
    meaning: 'Lakshmi',
    top: Color(0xFFFBDDE4),
    bottom: Color(0xFFF1BECB),
    ink: Color(0xFF3D1220),
    accent: Color(0xFF6E1B35),
  ),
  VerseCardTheme(
    id: 'tulsi',
    name: 'Tulsi',
    meaning: 'devotion to Vishnu',
    top: Color(0xFF20593A),
    bottom: Color(0xFF143F29),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFF3E3AC),
  ),
  VerseCardTheme(
    id: 'sandalwood',
    name: 'Sandalwood',
    meaning: 'calm and worship',
    top: Color(0xFFF0DFC2),
    bottom: Color(0xFFDFC79D),
    ink: Color(0xFF2F2010),
    accent: Color(0xFF573409),
  ),
  VerseCardTheme(
    id: 'night',
    name: 'Night',
    meaning: 'Shiva',
    top: Color(0xFF2C2047),
    bottom: Color(0xFF140D25),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFF2C572),
  ),
  VerseCardTheme(
    id: 'ganga',
    name: 'Ganga',
    meaning: 'the sacred river',
    top: Color(0xFFD5EFEA),
    bottom: Color(0xFFABDBD2),
    ink: Color(0xFF0B2E2A),
    accent: Color(0xFF0E453E),
  ),
];

/// A set of colors that the cards take turns with.
class CardPalette {
  const CardPalette(this.id, this.name, this.themeIds);
  final String id;
  final String name;
  final List<String> themeIds;
}

/// `VerseWidget.swift` repeats these sets. Change both together.
const cardPalettes = <CardPalette>[
  CardPalette('mixed', 'Festival colors', [
    'saffron',
    'turmeric',
    'peacock',
    'jasmine',
    'kumkum',
    'lotus',
    'tulsi',
    'sandalwood',
    'night',
    'ganga',
  ]),
  CardPalette('temple', 'Temple', [
    'saffron',
    'turmeric',
    'kumkum',
    'sandalwood',
    'night',
  ]),
  CardPalette('sunrise', 'Sunrise', [
    'jasmine',
    'turmeric',
    'lotus',
    'ganga',
    'sandalwood',
  ]),
  CardPalette('vrindavan', 'Vrindavan', [
    'peacock',
    'turmeric',
    'tulsi',
    'lotus',
    'night',
  ]),
];

VerseCardTheme verseCardTheme(String id) =>
    verseCardThemes.firstWhere((t) => t.id == id);

/// Whether [choice] names a palette or a single color.
bool isColorChoice(String? choice) =>
    cardPalettes.any((p) => p.id == choice) ||
    verseCardThemes.any((t) => t.id == choice);

/// The color of the verse at [position] among the cards being shown.
/// `VerseWidget.swift` has the same rule. Change both together.
VerseCardTheme themeAt(String choice, int position) {
  for (final palette in cardPalettes) {
    if (palette.id != choice) continue;
    return verseCardTheme(palette.themeIds[position % palette.themeIds.length]);
  }
  return verseCardTheme(choice);
}

/// The simple shapes behind the cards and on the wallpapers.
enum Motif {
  temple('Temple'),
  chakra('Chakra'),
  lotus('Lotus');

  const Motif(this.label);
  final String label;
}

/// The parts of a [Motif], to be filled one over the other. At most three lie
/// on the same spot, which keeps the text on them readable.
/// [at] is the middle of the foot of the temple and of the lotus, and the
/// middle of the wheel.
List<Path> _shapes(Motif motif, Offset at, double size) => switch (motif) {
  Motif.temple => [
    for (final scale in const [1.0, .7, .4]) _tower(at, size * scale),
  ],
  Motif.chakra => [_wheel(at, size)],
  Motif.lotus => [
    _petals(at, size, const [-80, -52, -26, 0, 26, 52, 80]),
    _petals(at, size * .82, const [-34, 0, 34]),
    _petals(at, size * .6, const [0]),
  ],
};

/// A temple tower, as wide as [size], with its pot on top.
Path _tower(Offset foot, double size) {
  final half = size / 2, neck = size * .11;
  final top = foot.dy - size * 1.12;
  final body = Path()
    ..moveTo(foot.dx - half, foot.dy)
    ..cubicTo(
      foot.dx - half,
      foot.dy - size * .5,
      foot.dx - half * .56,
      top + size * .14,
      foot.dx - neck,
      top,
    )
    ..lineTo(foot.dx + neck, top)
    ..cubicTo(
      foot.dx + half * .56,
      top + size * .14,
      foot.dx + half,
      foot.dy - size * .5,
      foot.dx + half,
      foot.dy,
    )
    ..close();
  final crown = Path()
    ..addOval(
      Rect.fromCenter(
        center: Offset(foot.dx, top - size * .025),
        width: size * .32,
        height: size * .085,
      ),
    )
    ..addOval(
      Rect.fromCircle(
        center: Offset(foot.dx, top - size * .1),
        radius: size * .042,
      ),
    );
  // One path, so that nothing is drawn twice.
  return Path.combine(PathOperation.union, body, crown);
}

/// A wheel with sixteen spokes. [size] is its radius.
Path _wheel(Offset center, double size) {
  Path disc(double radius) =>
      Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  Path ring(double outer, double inner) =>
      Path.combine(PathOperation.difference, disc(outer), disc(inner));
  // The rings are hollow only with this rule. Nothing overlaps.
  final wheel = Path()
    ..fillType = PathFillType.evenOdd
    ..addPath(ring(size, size * .84), Offset.zero)
    ..addPath(ring(size * .24, size * .1), Offset.zero);
  for (var i = 0; i < 16; i++) {
    final way = Offset.fromDirection(i * math.pi / 8);
    final side = Offset(-way.dy, way.dx) * size;
    final from = center + way * (size * .28), to = center + way * (size * .8);
    wheel.addPolygon([
      from - side * .012,
      to - side * .036,
      to + side * .036,
      from + side * .012,
    ], true);
  }
  return wheel;
}

/// Lotus petals as long as [size], each turned by its [degrees].
Path _petals(Offset foot, double size, List<double> degrees) {
  var all = Path();
  for (final turn in degrees) {
    final petal = Path()
      ..cubicTo(-size * .34, -size * .4, -size * .2, -size * .76, 0, -size)
      ..cubicTo(size * .2, -size * .76, size * .34, -size * .4, 0, 0)
      ..close();
    final place = Matrix4.translationValues(foot.dx, foot.dy, 0)
      ..rotateZ(turn * math.pi / 180);
    all = Path.combine(
      PathOperation.union,
      all,
      petal.transform(place.storage),
    );
  }
  return all;
}

/// Draws a [Motif] in soft tones of one color.
class MotifPainter extends CustomPainter {
  const MotifPainter({
    required this.motif,
    required this.color,
    this.opacity = .055,
  });

  final Motif motif;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final fill = Paint()..color = color.withValues(alpha: opacity);
    final (at, large) = switch (motif) {
      Motif.temple => (Offset(size.width / 2, size.height), size.width * .92),
      Motif.chakra => (
        Offset(size.width * .78, size.height * .84),
        size.width * .74,
      ),
      Motif.lotus => (
        Offset(size.width / 2, size.height - size.width * .1),
        size.width * .62,
      ),
    };
    for (final shape in _shapes(motif, at, large)) {
      canvas.drawPath(shape, fill);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MotifPainter old) =>
      old.motif != motif || old.color != color || old.opacity != opacity;
}

/// The larger, quieter version of the shapes on the panel above a verse.
class PanelPainter extends CustomPainter {
  const PanelPainter({required this.motif, required this.color});
  final Motif motif;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color.withValues(alpha: .075);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    // Drawn for 400 by 360 points, then grown to cover the panel.
    final scale = math.max(size.width / 400, size.height / 360);
    canvas.translate(
      (size.width - 400 * scale) / 2,
      (size.height - 360 * scale) / 2,
    );
    canvas.scale(scale);
    final (at, large) = switch (motif) {
      Motif.temple => (const Offset(200, 372), 262.0),
      Motif.chakra => (const Offset(330, 60), 190.0),
      Motif.lotus => (const Offset(214, 336), 236.0),
    };
    for (final shape in _shapes(motif, at, large)) {
      canvas.drawPath(shape, fill);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PanelPainter old) =>
      old.motif != motif || old.color != color;
}

/// The color of a card for small things on the page around it, where it is easy
/// to see there. Otherwise black or white.
Color easyOn(Color page, VerseCardTheme theme) {
  final ground = page.computeLuminance();
  return [theme.top, theme.bottom].firstWhere(
    (color) {
      final light = color.computeLuminance();
      return (math.max(light, ground) + .05) /
              (math.min(light, ground) + .05) >=
          4.5;
    },
    orElse: () =>
        ground > .5 ? const Color(0xFF1D1D1F) : const Color(0xFFFFFFFF),
  );
}
