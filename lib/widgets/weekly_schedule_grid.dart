import 'package:flutter/material.dart';

class ScheduleBlockItem {
  final String id;
  final String code;       // e.g. "EL 367"
  final String title;      // e.g. "Artificial Intelligence"
  final String venue;      // e.g. "LH 7" or "Online / VLE"
  final String groupTag;   // e.g. "B only" or "A + B"
  final int dayIndex;      // 1 = Mon .. 5 = Fri
  final double startHour;  // e.g. 7.0, 11.0, 13.5
  final double endHour;    // e.g. 9.0, 13.0, 15.5
  final bool isDashed;
  final bool canModify;

  const ScheduleBlockItem({
    required this.id,
    required this.code,
    required this.title,
    required this.venue,
    required this.groupTag,
    required this.dayIndex,
    required this.startHour,
    required this.endHour,
    required this.isDashed,
    required this.canModify,
  });

  String get timeLabel {
    String fmt(double h) {
      final hr = h.floor().toString().padLeft(2, '0');
      final min = ((h - h.floor()) * 60).round().toString().padLeft(2, '0');
      return '$hr:$min';
    }
    return '${fmt(startHour)}–${fmt(endHour)}';
  }
}

class WeeklyScheduleGrid extends StatelessWidget {
  final List<ScheduleBlockItem> items;
  final List<DateTime> weekDates; // 5 dates Mon..Fri
  final void Function(ScheduleBlockItem item)? onTapItem;

  const WeeklyScheduleGrid({
    super.key,
    required this.items,
    required this.weekDates,
    this.onTapItem,
  });

  static const double _startAxisHour = 7.0;
  static const double _endAxisHour = 17.0;
  static const double _hourHeight = 68.0;
  static const double _gutterWidth = 54.0;
  static const double _dayColWidth = 148.0;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final currentHour = now.hour + now.minute / 60.0;
    const dayNames = ['MON', 'TUE', 'WED', 'THU', 'FRI'];

    return Container(
      color: const Color(0xFF16181D),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: _gutterWidth + (_dayColWidth * 5),
          child: Column(
            children: [
              // Sticky Day Header Row
              Container(
                height: 46,
                decoration: const BoxDecoration(
                  color: Color(0xFF1B1E24),
                  border: Border(bottom: BorderSide(color: Color(0xFF2A2E39))),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: _gutterWidth),
                    for (int d = 0; d < 5; d++)
                      Container(
                        width: _dayColWidth,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          border: Border(left: BorderSide(color: Color(0xFF262A34))),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${dayNames[d]} ',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${weekDates[d].day}',
                              style: TextStyle(
                                color: weekDates[d].day == now.day
                                    ? const Color(0xFF4EA8DE)
                                    : Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Scrollable Time Body
              Expanded(
                child: SingleChildScrollView(
                  child: SizedBox(
                    height: (_endAxisHour - _startAxisHour) * _hourHeight,
                    child: Stack(
                      children: [
                        // Horizontal hour lines & time labels
                        for (int h = _startAxisHour.toInt(); h < _endAxisHour.toInt(); h++)
                          Positioned(
                            top: (h - _startAxisHour) * _hourHeight,
                            left: 0,
                            right: 0,
                            height: _hourHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: _gutterWidth,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 4, right: 8),
                                    child: Text(
                                      '${h.toString().padLeft(2, '0')}:00',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        color: Colors.white38,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        top: BorderSide(color: Color(0xFF242832)),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        // Vertical day dividers
                        for (int d = 0; d < 5; d++)
                          Positioned(
                            top: 0,
                            bottom: 0,
                            left: _gutterWidth + d * _dayColWidth,
                            width: 1,
                            child: Container(color: const Color(0xFF242832)),
                          ),
                        // Event / Class Cards
                        for (final item in items)
                          Positioned(
                            top: (item.startHour - _startAxisHour) * _hourHeight + 2,
                            left: _gutterWidth + (item.dayIndex - 1) * _dayColWidth + 3,
                            width: _dayColWidth - 6,
                            height: ((item.endHour - item.startHour) * _hourHeight - 4)
                                .clamp(44.0, 500.0),
                            child: GestureDetector(
                              onTap: () => onTapItem?.call(item),
                              child: CustomPaint(
                                painter: _DashedCardBorderPainter(isDashed: item.isDashed),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF232730),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            item.timeLabel,
                                            style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 10.5,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF2E3440),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              item.groupTag,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          if (item.canModify)
                                            const Icon(Icons.edit, size: 12, color: Color(0xFF4EA8DE)),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        item.code,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.venue,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // Live Blue Current-Time Indicator Line
                        if (currentHour >= _startAxisHour &&
                            currentHour <= _endAxisHour &&
                            now.weekday >= 1 &&
                            now.weekday <= 5)
                          Positioned(
                            top: (currentHour - _startAxisHour) * _hourHeight,
                            left: _gutterWidth + (now.weekday - 1) * _dayColWidth,
                            width: _dayColWidth,
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF4EA8DE),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Expanded(
                                  child: Container(height: 2, color: const Color(0xFF4EA8DE)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedCardBorderPainter extends CustomPainter {
  final bool isDashed;
  _DashedCardBorderPainter({required this.isDashed});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    final paint = Paint()
      ..color = const Color(0xFF4A5060)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    if (!isDashed) {
      canvas.drawRRect(rrect, paint);
      return;
    }

    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 5), paint);
        distance += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCardBorderPainter old) => old.isDashed != isDashed;
}