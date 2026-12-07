import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';
import '../../core/localization/work_duration.dart';

class DailyWorkChart extends StatefulWidget {
  const DailyWorkChart({required this.days, super.key});
  final List<Map<String, dynamic>> days;
  @override
  State<DailyWorkChart> createState() => _DailyWorkChartState();
}

class _DailyWorkChartState extends State<DailyWorkChart> {
  String _metric = 'worked_minutes';
  int? _selected;

  @override
  Widget build(BuildContext context) {
    if (widget.days.isEmpty) return const AppText('Нет данных за период');
    final values = widget.days
        .map(
          (day) =>
              (num.tryParse('${day[_metric]}') ?? 0).toDouble() /
              (_metric == 'worked_minutes' ? 60 : 1),
        )
        .toList();
    final last = values.lastIndexWhere((v) => v > 0);
    final index = (_selected ?? (last < 0 ? values.length - 1 : last)).clamp(
      0,
      values.length - 1,
    );
    final day = widget.days[index];
    final date = '${day['date']}'
        .substring(5, 10)
        .split('-')
        .reversed
        .join('.');
    final value = _metric == 'worked_minutes'
        ? workDuration(null, minutes: day[_metric])
        : '${_metric == 'arrived' ? day[_metric] : values[index].toStringAsFixed(2)}${_metric == 'approved_volume_m3' ? ' м³' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppText(
          'Динамика работ',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        SegmentedButton<String>(
          showSelectedIcon: false,
          selected: {_metric},
          segments: const [
            ButtonSegment(value: 'worked_minutes', label: AppText('Часы')),
            ButtonSegment(value: 'arrived', label: AppText('Выходы')),
            ButtonSegment(value: 'approved_volume_m3', label: AppText('Объём')),
          ],
          onSelectionChanged: (value) => setState(() => _metric = value.first),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            void select(double x) => setState(
              () => _selected =
                  (((x - 32) / (constraints.maxWidth - 40)) * values.length)
                      .floor()
                      .clamp(0, values.length - 1),
            );
            return Semantics(
              label: tr(context, 'Динамика работ'),
              value: '$date: $value',
              child: GestureDetector(
                onTapDown: (event) => select(event.localPosition.dx),
                onHorizontalDragUpdate: (event) =>
                    select(event.localPosition.dx),
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _BarPainter(
                      values: values,
                      dates: widget.days
                          .map((row) => '${row['date']}')
                          .toList(),
                      selected: index,
                      colors: Theme.of(context).colorScheme,
                      textStyle: Theme.of(context).textTheme.labelSmall!
                          .copyWith(fontSize: 10),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        if (values.every((value) => value == 0))
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: AppText('Нет данных за период'),
          ),
        Row(
          children: [
            IconButton(
              tooltip: tr(context, 'Предыдущий день'),
              onPressed: index == 0
                  ? null
                  : () => setState(() => _selected = index - 1),
              icon: const Icon(LucideIcons.chevronLeft, size: 18),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(date, style: Theme.of(context).textTheme.labelMedium),
                  AppText(
                    value,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: tr(context, 'Следующий день'),
              onPressed: index == values.length - 1
                  ? null
                  : () => setState(() => _selected = index + 1),
              icon: const Icon(LucideIcons.chevronRight, size: 18),
            ),
          ],
        ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.values,
    required this.dates,
    required this.selected,
    required this.colors,
    required this.textStyle,
  });
  final List<double> values;
  final List<String> dates;
  final int selected;
  final ColorScheme colors;
  final TextStyle textStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = values.fold<double>(0, math.max);
    final max = maxValue == 0 ? 1.0 : maxValue;
    final width = size.width - 40;
    final height = size.height - 34;
    final step = width / values.length;
    final grid = Paint()..color = colors.outlineVariant;
    void label(String text, Offset position, {bool centered = false}) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: textStyle.copyWith(color: colors.onSurfaceVariant),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        position - Offset(centered ? painter.width / 2 : 0, 0),
      );
    }

    for (var i = 0; i <= 2; i++) {
      final y = 8 + height - height * i / 2;
      canvas.drawLine(Offset(32, y), Offset(size.width - 8, y), grid);
      final value = max * i / 2;
      label(
        value == value.roundToDouble()
            ? '${value.toInt()}'
            : value.toStringAsFixed(1),
        Offset(0, y - 6),
      );
    }
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final h = values[i] / max * height;
      final rect = Rect.fromLTWH(
        32 + i * step + step * .19,
        8 + height - h,
        step * .62,
        h,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()
          ..color = colors.primary.withValues(alpha: i == selected ? 1 : .45),
      );
    }
    for (final i in {
      0,
      values.length ~/ 3,
      values.length * 2 ~/ 3,
      values.length - 1,
    }) {
      label(
        dates[i].substring(5, 10).split('-').reversed.join('.'),
        Offset(32 + (i + .5) * step, size.height - 14),
        centered: true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.selected != selected ||
      oldDelegate.colors != colors;
}

class TodayAttendanceChart extends StatelessWidget {
  const TodayAttendanceChart({required this.today, super.key});
  final Map<String, dynamic> today;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if ((today['total'] as num? ?? 0) == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppText(
            'Сегодня на объектах',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Icon(LucideIcons.calendarClock, color: colors.onSurfaceVariant),
          const SizedBox(height: 10),
          const AppText('Сегодня отметок и расписаний нет'),
        ],
      );
    }
    final parts = [
      ('На работе', today['working'] ?? 0, colors.primary),
      ('Завершили работу', today['finished'] ?? 0, colors.tertiary),
      ('Ещё не пришли', today['waiting'] ?? 0, colors.secondary),
      ('Отсутствуют', today['absent'] ?? 0, colors.error),
      ('Уважительная причина', today['excused'] ?? 0, colors.outline),
      ('Без отметок', today['unmarked'] ?? 0, colors.outlineVariant),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppText(
          'Сегодня на объектах',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 18),
        Center(
          child: SizedBox.square(
            dimension: 150,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _RingPainter(
                      parts: parts
                          .map((row) => ((row.$2 as num).toDouble(), row.$3))
                          .toList(),
                      empty: colors.outlineVariant,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${today['arrived'] ?? 0}',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const AppText('Пришли'),
                    AppText('Всего: ${today['total'] ?? 0}'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        for (final part in parts.where((part) => (part.$2 as num) > 0))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: part.$3,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: AppText(part.$1)),
                Text('${part.$2}'),
              ],
            ),
          ),
        if ((today['total'] as num? ?? 0) == 0)
          const Center(child: AppText('Сегодня отметок и расписаний нет')),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.parts, required this.empty});
  final List<(double, Color)> parts;
  final Color empty;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(10);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;
    final total = parts.fold<double>(0, (sum, part) => sum + part.$1);
    if (total == 0) {
      canvas.drawOval(rect, paint..color = empty);
      return;
    }
    var start = -math.pi / 2;
    for (final part in parts.where((part) => part.$1 > 0)) {
      final sweep = math.pi * 2 * part.$1 / total;
      canvas.drawArc(rect, start, sweep, false, paint..color = part.$2);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.parts != parts || oldDelegate.empty != empty;
}
