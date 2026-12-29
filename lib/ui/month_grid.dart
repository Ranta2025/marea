import 'package:material_ui/material_ui.dart';

import '../domain/day.dart';
import 'common.dart';
import 'palette.dart';

enum DayMark { period, likely, fertile, entry }

/// One month, Monday first, with buttons to move between months.
class MonthGrid extends StatefulWidget {
  const MonthGrid({
    super.key,
    required this.today,
    required this.marksOf,
    required this.onTap,
    this.initial,
    this.last,
  });

  final DateTime today;
  final Set<DayMark> Function(DateTime day) marksOf;
  final ValueChanged<DateTime> onTap;
  final DateTime? initial;

  /// Days after this one are disabled.
  final DateTime? last;

  @override
  State<MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<MonthGrid> {
  late DateTime _month = _first(widget.initial ?? widget.today);

  static DateTime _first(DateTime day) => DateTime.utc(day.year, day.month);

  void _move(int months) =>
      setState(() => _month = DateTime.utc(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final name = monthName(_month);
    final title = '${name[0].toUpperCase()}${name.substring(1)} ${_month.year}';
    final days = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final blanks = _month.weekday - 1;
    final last = widget.last;
    final canGoOn = last == null || _month.isBefore(_first(last));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: GestureDetector(
        onHorizontalDragEnd: (drag) {
          final speed = drag.primaryVelocity ?? 0;
          if (speed > 200) _move(-1);
          if (speed < -200 && canGoOn) _move(1);
        },
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Mes anterior',
                  onPressed: () => _move(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(child: Center(child: SectionTitle(title))),
                IconButton(
                  tooltip: 'Mes siguiente',
                  onPressed: canGoOn ? () => _move(1) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            ExcludeSemantics(
              child: Row(
                children: [
                  for (final letter in 'LMXJVSD'.split(''))
                    Expanded(
                      child: Center(
                        child: Text(
                          letter,
                          style: TextStyle(fontSize: 14, color: colors.muted),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            // Always six weeks, so nothing below moves between months.
            for (var week = 0; week < 6; week++)
              Row(
                children: [
                  for (var i = week * 7; i < week * 7 + 7; i++)
                    Expanded(
                      child: i < blanks || i >= blanks + days
                          ? const SizedBox(height: 48)
                          : _day(_month.plusDays(i - blanks)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _day(DateTime day) {
    final colors = context.colors;
    final marks = widget.marksOf(day);
    final period = marks.contains(DayMark.period);
    final likely = marks.contains(DayMark.likely);
    final fertile = marks.contains(DayMark.fertile);
    final isToday = day == widget.today;
    final enabled = widget.last == null || !day.isAfter(widget.last!);
    final ink = period
        ? Palette.onPeriod
        : enabled
        ? colors.ink
        : colors.muted.withValues(alpha: 0.5);
    return Semantics(
      button: enabled,
      label: [
        longDate(day),
        if (isToday) 'hoy',
        if (period) 'período',
        if (likely) 'probable',
        if (fertile) 'días fértiles estimados',
        if (marks.contains(DayMark.entry)) 'con notas',
      ].join(', '),
      excludeSemantics: true,
      onTap: enabled ? () => widget.onTap(day) : null,
      child: Padding(
        padding: const EdgeInsets.all(1.5),
        child: Material(
          color: period
              ? colors.period
              : fertile
              ? colors.soft
              : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: isToday
                ? BorderSide(color: colors.deep, width: 2.5)
                : likely
                ? BorderSide(color: colors.period, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? () => widget.onTap(day) : null,
            child: SizedBox(
              height: 45,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      fontSize: 16,
                      color: ink,
                      fontWeight: period || likely || isToday
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                  if (marks.contains(DayMark.entry))
                    Positioned(
                      bottom: 5,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: period ? Palette.onPeriod : colors.deep,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for a day up to [last], or to [today]. Null when she closes it.
Future<DateTime?> pickDay(
  BuildContext context, {
  required String title,
  required DateTime today,
  DateTime? last,
  Set<DayMark> Function(DateTime)? marksOf,
  DateTime? initial,
}) => showModalBottomSheet<DateTime>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          MonthGrid(
            today: today,
            initial: initial,
            last: last ?? today,
            marksOf: marksOf ?? (_) => const {},
            onTap: (day) => Navigator.pop(context, day),
          ),
        ],
      ),
    ),
  ),
);
