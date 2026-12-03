import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../drama/drama_theme.dart';

/// 소리 나는 곳.
enum Artic { lips, alveolar, palatal, velar, glottal, vowel }

/// 입 단면 한 장의 상태 — 어디서 닿는지, 코로 나가는지, 모음이면 혀의 앞뒤·높낮이와 입술 둥글리기.
class ArticState {
  final Artic place;
  final bool nasal, fricative, lateral, puff, round;
  final double fx, fy; // 모음: 0 = 앞/높음, 1 = 뒤/낮음
  const ArticState(this.place, {this.nasal = false, this.fricative = false, this.lateral = false, this.puff = false})
      : round = false,
        fx = 0.5,
        fy = 0.5;
  const ArticState.vowel(this.fx, this.fy, {this.round = false})
      : place = Artic.vowel,
        nasal = false,
        fricative = false,
        lateral = false,
        puff = false;
  ArticState withPuff() => place == Artic.vowel ? this : ArticState(place, nasal: nasal, fricative: fricative, lateral: lateral, puff: true);

  @override
  bool operator ==(Object other) => other is ArticState && other.place == place && other.nasal == nasal && other.fricative == fricative && other.lateral == lateral && other.puff == puff && other.round == round && other.fx == fx && other.fy == fy;
  @override
  int get hashCode => Object.hash(place, nasal, fricative, lateral, puff, round, fx, fy);
}

/// 옆에서 본 입 안(얼굴이 왼쪽을 봄) — 베트남어앱 articulation_painter 와 같은 방식(CustomPainter)으로 새로 그렸다.
/// 분홍 = 혀, 빨간 점 = 소리 나는 곳(모음은 혀가 가장 높은 곳). 콧소리면 코로 나가는 바람, 거센소리면 입 밖 바람을 그린다.
class MouthSection extends StatelessWidget {
  final ArticState state;
  const MouthSection({super.key, required this.state});

  static String placeLabel(ArticState s) => switch (s.place) {
        Artic.lips => tr('두 입술'),
        Artic.alveolar => tr('혀끝 + 윗잇몸'),
        Artic.palatal => tr('혓바닥 + 센입천장'),
        Artic.velar => tr('혀 뒤 + 여린입천장'),
        Artic.glottal => tr('목청'),
        Artic.vowel => tr('혀가 가장 높은 곳'),
      };

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 240 / 180,
        child: CustomPaint(key: ValueKey('mouth-${state.place.name}'), painter: _MouthPainter(state, tr('코'))),
      );
}

class _MouthPainter extends CustomPainter {
  final ArticState s;
  final String noseLabel;
  _MouthPainter(this.s, this.noseLabel);

  static const _red = Color(0xFFE5282D);
  static const _tongue = Color(0xFFF4A7B0);

  /// 점들을 지나는 매끈한 선(Catmull-Rom → 3차 베지어).
  static void _smooth(Path p, List<Offset> pts) {
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i == 0 ? pts[i] : pts[i - 1];
      final p1 = pts[i], p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      final c1 = p1 + (p2 - p0) / 6, c2 = p2 - (p3 - p1) / 6;
      p.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 180);
    final vowel = s.place == Artic.vowel;
    final jd = vowel ? s.fy * 10 : 0.0; // 낮은 모음일수록 턱이 내려간다
    final closed = s.place == Artic.lips;
    final lx = s.round ? -6.0 : 0.0; // 둥근 입술은 앞으로 나온다

    final line = Paint()
      ..color = DramaColors.ink.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final faint = Paint()
      ..color = DramaColors.ink.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final tooth = Paint()..color = Colors.white;

    // 얼굴 옆선: 이마 → 코 → 윗입술
    canvas.drawPath(
        Path()
          ..moveTo(40, 4)
          ..quadraticBezierTo(30, 24, 10, 42)
          ..quadraticBezierTo(8, 50, 22, 52),
        faint);
    // 코 안(천장)과 목 뒷벽
    canvas.drawPath(
        Path()
          ..moveTo(30, 40)
          ..quadraticBezierTo(110, 18, 196, 40)
          ..lineTo(196, 172),
        line);

    // 윗입술
    final upLipY = closed ? 78.0 : (s.round ? 72.0 : 70.0);
    canvas.drawPath(
        Path()
          ..moveTo(22, 52)
          ..quadraticBezierTo(14 + lx, 60, 16 + lx, upLipY)
          ..quadraticBezierTo(24 + lx, upLipY + 2, 32, 66),
        line);
    // 윗니
    final upTeeth = Path()
      ..moveTo(34, 62)
      ..lineTo(34, 80)
      ..lineTo(40, 80)
      ..lineTo(45, 64)
      ..close();
    canvas.drawPath(upTeeth, tooth);
    canvas.drawPath(upTeeth, line..strokeWidth = 1.4);
    line.strokeWidth = 2;

    // 잇몸 → 센입천장 → 여린입천장
    final roof = Path()
      ..moveTo(45, 64)
      ..quadraticBezierTo(48, 56, 58, 54)
      ..cubicTo(80, 44, 120, 38, 146, 50);
    if (s.nasal) {
      roof.cubicTo(160, 58, 166, 72, 168, 86); // 내려온 여린입천장 — 코 길이 열림
    } else {
      roof.cubicTo(164, 52, 182, 46, 196, 44); // 올라간 여린입천장 — 코 길을 막음
    }
    canvas.drawPath(roof, line);

    // 아랫입술·턱
    final loLipY = closed ? 80.0 : 92.0 + jd;
    canvas.drawPath(
        Path()
          ..moveTo(34, 96 + jd)
          ..quadraticBezierTo(24 + lx, loLipY - 2, 16 + lx, loLipY + 2)
          ..quadraticBezierTo(12 + lx, loLipY + 14, 24, 112 + jd)
          ..quadraticBezierTo(22, 138 + jd, 40, 146 + jd)
          ..quadraticBezierTo(110, 158, 176, 150),
        faint);
    // 아랫니
    final loTeeth = Path()
      ..moveTo(36, 106 + jd)
      ..lineTo(38, 90 + jd)
      ..lineTo(43, 90 + jd)
      ..lineTo(44, 108 + jd)
      ..close();
    canvas.drawPath(loTeeth, tooth);
    canvas.drawPath(loTeeth, line..strokeWidth = 1.4);
    line.strokeWidth = 2;

    // 혀 — 끝·날·등·뒤·뿌리 다섯 점
    final pts = _tongue5(jd);
    final tongue = Path()..moveTo(44, 110 + jd);
    _smooth(tongue, [Offset(44, 110 + jd), ...pts, const Offset(178, 112), const Offset(180, 150)]);
    tongue
      ..quadraticBezierTo(120, 146, 60, 128 + jd)
      ..close();
    canvas.drawPath(tongue, Paint()..color = _tongue);
    canvas.drawPath(tongue, line..color = const Color(0xFFC0606E));
    line.color = DramaColors.ink.withValues(alpha: 0.7);

    // 목청(성대)
    canvas.drawLine(const Offset(180, 158), const Offset(196, 158), line);

    // 바람: 콧소리 → 코로, 거센소리 → 입 밖으로
    final air = Paint()
      ..color = DramaColors.jade
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    if (s.nasal) {
      final a = Path()
        ..moveTo(186, 150)
        ..lineTo(186, 64)
        ..quadraticBezierTo(150, 30, 40, 44);
      canvas.drawPath(a, air);
      _arrowHead(canvas, const Offset(40, 44), const Offset(-1, 0.1), air);
      _text(canvas, noseLabel, const Offset(100, 24), DramaColors.jade, 10, FontWeight.w800);
    }
    if (s.puff) {
      for (final dy in [-6.0, 0.0, 6.0]) {
        canvas.drawLine(Offset(10 + lx, 84 + dy), Offset(1 + lx, 84 + dy * 1.6), air);
      }
    }

    // 빨간 점 + 이름
    final spot = _spot(pts);
    canvas.drawCircle(spot, 10, Paint()..color = _red.withValues(alpha: 0.22));
    canvas.drawCircle(spot, 5, Paint()..color = _red);
    canvas.drawCircle(
        spot,
        5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    canvas.restore();
  }

  /// 혀 윗면 다섯 점(끝 → 뿌리 쪽).
  List<Offset> _tongue5(double jd) {
    switch (s.place) {
      case Artic.alveolar:
        final gap = s.fricative ? 5.0 : 0.0; // ㅅ 은 닿을 듯 말 듯 — 좁은 틈으로 바람
        return [Offset(50, 64 + gap), Offset(62, 76), const Offset(104, 78), const Offset(150, 88), const Offset(172, 104)];
      case Artic.palatal:
        return const [Offset(46, 94), Offset(64, 64), Offset(92, 50), Offset(136, 74), Offset(170, 100)];
      case Artic.velar:
        return const [Offset(46, 96), Offset(70, 88), Offset(112, 70), Offset(147, 54), Offset(170, 96)];
      case Artic.vowel:
        final px = 72 + s.fx * 72, py = 58 + s.fy * 28;
        final tip = Offset(46, 96 + jd * 0.6);
        return [tip, Offset((tip.dx + px) / 2 - 4, (tip.dy + py) / 2 - (1 - s.fx) * 6), Offset(px, py), Offset(px + 24 > 158 ? 158 : px + 24, py + 16), const Offset(172, 106)];
      case Artic.lips || Artic.glottal:
        return const [Offset(46, 96), Offset(66, 86), Offset(108, 78), Offset(150, 88), Offset(172, 104)];
    }
  }

  Offset _spot(List<Offset> pts) => switch (s.place) {
        Artic.lips => Offset(16 + (s.round ? -6 : 0), 79),
        Artic.alveolar => const Offset(50, 60),
        Artic.palatal => const Offset(90, 46),
        Artic.velar => const Offset(148, 50),
        Artic.glottal => const Offset(188, 158),
        Artic.vowel => pts[2] - const Offset(0, 4),
      };

  static void _arrowHead(Canvas c, Offset at, Offset dir, Paint p) {
    final d = dir / dir.distance;
    final n = Offset(-d.dy, d.dx);
    c.drawLine(at, at - d * 7 + n * 4, p);
    c.drawLine(at, at - d * 7 - n * 4, p);
  }

  static void _text(Canvas c, String t, Offset at, Color color, double size, FontWeight w) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontSize: size, color: color, fontWeight: w)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, at - Offset(tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(_MouthPainter old) => old.s != s || old.noseLabel != noseLabel;
}
