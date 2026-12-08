import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/l10n.dart';

import '../../drama/drama_theme.dart';

/// TOPIK 말하기 5단계(자료 설명하기) 그래프 — 자료 JSON 의 chart 하나를 앱이 직접 그린다(그림 파일·패키지 없음, 사용자 결정 12-03).
/// chart = {type: bar|line, title, title_en, labels, values, unit, note, note_en}.
/// bar = 가로 막대(긴 이름도 읽히게) · line = 점과 선(값은 점 위에).
class TopikChart extends StatelessWidget {
  final Map<String, dynamic> chart;
  const TopikChart({super.key, required this.chart});

  static String fmt(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    final labels = (chart['labels'] as List).cast<String>();
    final values = [for (final v in chart['values'] as List) (v as num).toDouble()];
    final unit = chart['unit'] as String? ?? '';
    final line = chart['type'] == 'line';
    return Container(
      key: ValueKey('topik-chart-${chart['title']}'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: DramaColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(chart['title'] as String, style: const TextStyle(color: DramaColors.ink, fontSize: 14, fontWeight: FontWeight.w800)),
        if (chart['title_en'] != null)
          Text(gl(chart['title_en'] as String), style: const TextStyle(color: DramaColors.muted, fontSize: 11.5)),
        const SizedBox(height: 10),
        if (line) _line(labels, values, unit) else ..._bars(labels, values, unit),
        const SizedBox(height: 6),
        Text('${chart['note'] ?? ''}${line && unit.isNotEmpty ? ' · 단위: $unit' : ''}',
            style: const TextStyle(color: DramaColors.muted, fontSize: 11)),
      ]),
    );
  }

  List<Widget> _bars(List<String> labels, List<double> values, String unit) {
    final top = values.fold<double>(0, math.max);
    final best = values.indexOf(top);
    return [
      for (var i = 0; i < labels.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            SizedBox(
              width: 92,
              child: Text(labels[i], maxLines: 2, style: const TextStyle(color: DramaColors.body, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.2)),
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final w = top <= 0 ? 0.0 : (c.maxWidth - 52) * values[i] / top;
                return Row(children: [
                  Container(
                    width: math.max(w, 2),
                    height: 16,
                    decoration: BoxDecoration(color: i == best ? DramaColors.jade : DramaColors.jade.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(4)),
                  ),
                  const SizedBox(width: 6),
                  Text('${fmt(values[i])}$unit', style: const TextStyle(color: DramaColors.ink, fontSize: 12.5, fontWeight: FontWeight.w800)),
                ]);
              }),
            ),
          ]),
        ),
    ];
  }

  Widget _line(List<String> labels, List<double> values, String unit) => SizedBox(
        height: 150,
        width: double.infinity,
        child: CustomPaint(painter: _LinePainter(labels, values)),
      );
}

class _LinePainter extends CustomPainter {
  final List<String> labels;
  final List<double> values;
  _LinePainter(this.labels, this.values);

  TextPainter _tp(String s, TextStyle st) => TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const padTop = 20.0, padBottom = 22.0, padX = 24.0;
    final top = values.reduce(math.max), low = 0.0;
    final h = size.height - padTop - padBottom;
    final step = values.length == 1 ? 0.0 : (size.width - padX * 2) / (values.length - 1);
    Offset at(int i) => Offset(padX + step * i, padTop + h - (top == low ? 0 : (values[i] - low) / (top - low) * h));
    // 바닥선
    canvas.drawLine(Offset(0, padTop + h), Offset(size.width, padTop + h), Paint()..color = DramaColors.line..strokeWidth = 1);
    // 아래 칠하기 + 선
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    final fill = Path.from(path)
      ..lineTo(at(values.length - 1).dx, padTop + h)
      ..lineTo(at(0).dx, padTop + h)
      ..close();
    canvas.drawPath(fill, Paint()..color = DramaColors.jadeSoft);
    canvas.drawPath(path, Paint()
      ..color = DramaColors.jade
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke);
    for (var i = 0; i < values.length; i++) {
      final p = at(i);
      canvas.drawCircle(p, 4, Paint()..color = DramaColors.jade);
      canvas.drawCircle(p, 2, Paint()..color = Colors.white);
      final v = _tp(TopikChart.fmt(values[i]), const TextStyle(color: DramaColors.ink, fontSize: 11.5, fontWeight: FontWeight.w800));
      v.paint(canvas, Offset(p.dx - v.width / 2, p.dy - v.height - 5));
      final l = _tp(labels[i], const TextStyle(color: DramaColors.body, fontSize: 10.5));
      l.paint(canvas, Offset((p.dx - l.width / 2).clamp(0, size.width - l.width), padTop + h + 5));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values || old.labels != labels;
}
