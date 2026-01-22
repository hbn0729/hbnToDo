import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/todo_provider.dart';
import '../models/session.dart';
import '../models/task.dart';

class WeeklyOverviewScreen extends StatefulWidget {
  const WeeklyOverviewScreen({super.key});

  @override
  State<WeeklyOverviewScreen> createState() => _WeeklyOverviewScreenState();
}

class _WeeklyOverviewScreenState extends State<WeeklyOverviewScreen> {
  // Toggle state: 0 for Overview, 1 for Summary
  int _selectedIndex = 0;
  DateTime _currentWeekStart = DateTime.now();

  @override
  void initState() {
    super.initState();
    _currentWeekStart = _getStartOfWeek(DateTime.now());
  }

  DateTime _getStartOfWeek(DateTime date) {
    // Assuming Monday start
    final weekday = date.weekday; // Mon=1
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: weekday - 1));
  }

  DateTime get _currentWeekEnd =>
      _currentWeekStart.add(const Duration(days: 6));

  void _changeWeek(int offset) {
    setState(() {
      _currentWeekStart = _currentWeekStart.add(Duration(days: offset * 7));
    });
  }

  @override
  Widget build(BuildContext context) {
    // If selectedIndex is 1, show placeholder for "Weekly Summary" as requested ("User will develop")
    // But the user said "My task is to develop 'Weekly Overview'".
    // I still need to render the structure.

    return Scaffold(
      appBar: AppBar(
        title: const Text('一周概览'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildCustomAppBar(),
            _buildDateNavigator(),
            Expanded(
              child: _selectedIndex == 0
                  ? _WeeklyTimetable(startDate: _currentWeekStart)
                  : _WeeklySummaryPanel(startDate: _currentWeekStart),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 0, label: Text('一周纵览')),
          ButtonSegment(value: 1, label: Text('一周总结')),
        ],
        selected: {_selectedIndex},
        onSelectionChanged: (value) {
          setState(() => _selectedIndex = value.first);
        },
      ),
    );
  }

  Widget _buildDateNavigator() {
    final startStr = DateFormat('yyyy-MM-dd').format(_currentWeekStart);
    final endStr = DateFormat('yyyy-MM-dd').format(_currentWeekEnd);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _changeWeek(-1),
            ),
            Text(
              "$startStr ~ $endStr",
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _changeWeek(1),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklySummaryPanel extends StatelessWidget {
  final DateTime startDate;

  const _WeeklySummaryPanel({required this.startDate});

  @override
  Widget build(BuildContext context) {
    final endOfWeek = startDate.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );

    return FutureBuilder<List<Session>>(
      future: Provider.of<TodoProvider>(
        context,
        listen: false,
      ).getSessionsInRange(startDate, endOfWeek),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        final sessions = snapshot.data ?? [];
        if (sessions.isEmpty) {
          return const Center(
            child: Text(
              '本周暂无专注记录',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        final provider = Provider.of<TodoProvider>(context, listen: false);
        final tasks = provider.tasks;
        final taskMap = {for (var t in tasks) t.id: t};

        final totalSeconds = sessions.fold<int>(
          0,
          (sum, s) => sum + s.durationSeconds,
        );

        final dates = List.generate(7, (i) => startDate.add(Duration(days: i)));

        final daySessions = <DateTime, List<Session>>{};
        for (final day in dates) {
          final dayStart = DateTime(day.year, day.month, day.day);
          final dayEnd = dayStart.add(const Duration(days: 1));
          final list = sessions.where((s) {
            final sStart = DateTime.fromMillisecondsSinceEpoch(s.startTime);
            final sEnd = DateTime.fromMillisecondsSinceEpoch(s.endTime);
            return sStart.isBefore(dayEnd) && sEnd.isAfter(dayStart);
          }).toList()..sort((a, b) => a.startTime.compareTo(b.startTime));
          daySessions[day] = list;
        }

        final gridItems = <Widget>[
          _buildSummaryCard(context, totalSeconds),
          ...dates.map((date) {
            return _buildDayCard(
              context,
              date,
              daySessions[date] ?? [],
              taskMap,
            );
          }),
        ];

        return Padding(
          padding: const EdgeInsets.all(12.0),
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
            ),
            itemCount: 8,
            itemBuilder: (context, index) {
              return gridItems[index];
            },
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard(BuildContext context, int totalSeconds) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '本周总览',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            Text(
              _formatDuration(totalSeconds),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _getEncourageText(totalSeconds),
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayCard(
    BuildContext context,
    DateTime date,
    List<Session> sessions,
    Map<String, Task> taskMap,
  ) {
    final isToday = _isSameDay(DateTime.now(), date);
    final daySeconds = sessions.fold<int>(
      0,
      (sum, s) => sum + s.durationSeconds,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDayHeader(context, date, daySeconds, isToday),
            const SizedBox(height: 8),
            Expanded(
              child: sessions.isEmpty
                  ? const SizedBox.shrink()
                  : ScrollConfiguration(
                      behavior: const _BounceScrollBehavior(),
                      child: ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: sessions.length,
                        itemBuilder: (context, index) {
                          final session = sessions[index];
                          final task = taskMap[session.taskId];
                          final color = task != null
                              ? Color(task.color)
                              : Colors.grey.shade400;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              task?.name ?? 'Unknown',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayHeader(
    BuildContext context,
    DateTime date,
    int daySeconds,
    bool isToday,
  ) {
    final title =
        '${_getWeekdayName(date.weekday)} ${DateFormat('MM-dd').format(date)}';
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (isToday) ...[
                const SizedBox(width: 6),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3B82F6),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
        Text(
          _formatDurationShort(daySeconds),
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _BounceScrollBehavior extends ScrollBehavior {
  const _BounceScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics();
  }
}

class _WeeklyTimetable extends StatelessWidget {
  final DateTime startDate;

  const _WeeklyTimetable({required this.startDate});

  @override
  Widget build(BuildContext context) {
    // We need to fetch sessions for this week range.
    final endOfWeek = startDate.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );

    return FutureBuilder<List<Session>>(
      future: Provider.of<TodoProvider>(
        context,
        listen: false,
      ).getSessionsInRange(startDate, endOfWeek),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        final sessions = snapshot.data ?? [];
        return LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TimeLabelsColumn(),
                  Expanded(
                    child: _DaysColumns(
                      startDate: startDate,
                      sessions: sessions,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TimeLabelsColumn extends StatelessWidget {
  final double hourHeight = 60.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      child: Column(
        children: [
          const SizedBox(height: 30), // Header offset
          ...List.generate(24, (index) {
            return SizedBox(
              height: hourHeight,
              child: Text(
                "$index", // 0, 1, ... 23
                style: const TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _DaysColumns extends StatelessWidget {
  final DateTime startDate;
  final List<Session> sessions;
  final double hourHeight = 60.0;
  final double minBlockHeight = 10.0;
  final double minLabelHeight = 22.0;
  final double minLabelArea = 700.0;

  const _DaysColumns({required this.startDate, required this.sessions});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TodoProvider>(context, listen: false);
    final tasks = provider.tasks;
    final taskMap = {for (var t in tasks) t.id: t};

    return Row(
      children: List.generate(7, (dayIndex) {
        final currentDate = startDate.add(Duration(days: dayIndex));
        final isToday = _isSameDay(DateTime.now(), currentDate);

        // Filter sessions that overlap this day
        final dayStart = DateTime(
          currentDate.year,
          currentDate.month,
          currentDate.day,
        );
        final dayEnd = dayStart.add(const Duration(days: 1));
        final daySessions = sessions.where((s) {
          final sStart = DateTime.fromMillisecondsSinceEpoch(s.startTime);
          final sEnd = DateTime.fromMillisecondsSinceEpoch(s.endTime);
          return sStart.isBefore(dayEnd) && sEnd.isAfter(dayStart);
        }).toList();

        return Expanded(
          child: Column(
            children: [
              // Header (Day Name & Date)
              Container(
                height: 50, // Header height
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isToday
                      ? Theme.of(context).primaryColor.withOpacity(0.1)
                      : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _getWeekdayName(currentDate.weekday),
                      style: TextStyle(
                        fontSize: 12,
                        color: isToday
                            ? Theme.of(context).primaryColor
                            : Colors.grey,
                      ),
                    ),
                    Text(
                      "${currentDate.day}",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isToday ? Theme.of(context).primaryColor : null,
                      ),
                    ),
                  ],
                ),
              ),
              // Time Slots Grid
              SizedBox(
                height: 24 * hourHeight, // 24 hours
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final layouts = _buildDayLayouts(
                      daySessions,
                      dayStart,
                      dayEnd,
                    );
                    final laneCount = layouts.isEmpty
                        ? 1
                        : layouts.map((e) => e.laneCount).reduce(max);
                    final laneWidth = (constraints.maxWidth - 2) / laneCount;

                    return Stack(
                      children: [
                        // Grid Lines
                        Column(
                          children: List.generate(24, (index) {
                            return Container(
                              height: hourHeight,
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: Colors.grey.withOpacity(0.1),
                                  ),
                                  right: BorderSide(
                                    color: Colors.grey.withOpacity(0.1),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                        // Session Blocks
                        ...layouts.map((layout) {
                          return _buildSessionBlock(
                            context,
                            layout,
                            taskMap,
                            laneWidth,
                          );
                        }),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildSessionBlock(
    BuildContext context,
    _SessionLayout layout,
    Map<String, Task> taskMap,
    double laneWidth,
  ) {
    final topOffset = layout.startMinute * (hourHeight / 60);
    final height = (layout.endMinute - layout.startMinute) * (hourHeight / 60);
    final task = taskMap[layout.session.taskId];
    final color = task != null ? Color(task.color) : Colors.grey;
    final width = laneWidth - 2;
    final area = width * height;
    final showLabel = height >= minLabelHeight && area >= minLabelArea;

    return Positioned(
      top: topOffset,
      left: 1 + (layout.laneIndex * laneWidth),
      width: width,
      height: height < minBlockHeight ? minBlockHeight : height,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: color.withOpacity(0.8),
          borderRadius: BorderRadius.circular(4),
        ),
        child: showLabel
            ? Text(
                task?.name ?? 'Unknown',
                style: const TextStyle(fontSize: 10, color: Colors.white),
                overflow: TextOverflow.fade,
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  List<_SessionLayout> _buildDayLayouts(
    List<Session> daySessions,
    DateTime dayStart,
    DateTime dayEnd,
  ) {
    final layouts = <_SessionLayout>[];
    final sorted = [...daySessions]
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final laneEndMinutes = <int>[];

    for (final session in sorted) {
      final sStart = DateTime.fromMillisecondsSinceEpoch(session.startTime);
      final sEnd = DateTime.fromMillisecondsSinceEpoch(session.endTime);

      final clampedStart = sStart.isBefore(dayStart) ? dayStart : sStart;
      final clampedEnd = sEnd.isAfter(dayEnd) ? dayEnd : sEnd;

      final startMinute = clampedStart.hour * 60 + clampedStart.minute;
      final endMinute = clampedEnd.hour * 60 + clampedEnd.minute;

      if (endMinute <= startMinute) {
        continue;
      }

      int laneIndex = 0;
      for (; laneIndex < laneEndMinutes.length; laneIndex++) {
        if (laneEndMinutes[laneIndex] <= startMinute) {
          break;
        }
      }

      if (laneIndex == laneEndMinutes.length) {
        laneEndMinutes.add(endMinute);
      } else {
        laneEndMinutes[laneIndex] = endMinute;
      }

      layouts.add(
        _SessionLayout(
          session: session,
          startMinute: startMinute,
          endMinute: endMinute,
          laneIndex: laneIndex,
          laneCount: laneEndMinutes.length,
        ),
      );
    }

    final totalLanes = laneEndMinutes.isEmpty ? 1 : laneEndMinutes.length;
    return layouts.map((e) => e.copyWith(laneCount: totalLanes)).toList();
  }
}

class _SessionLayout {
  final Session session;
  final int startMinute;
  final int endMinute;
  final int laneIndex;
  final int laneCount;

  _SessionLayout({
    required this.session,
    required this.startMinute,
    required this.endMinute,
    required this.laneIndex,
    required this.laneCount,
  });

  _SessionLayout copyWith({int? laneCount}) {
    return _SessionLayout(
      session: session,
      startMinute: startMinute,
      endMinute: endMinute,
      laneIndex: laneIndex,
      laneCount: laneCount ?? this.laneCount,
    );
  }
}

String _getWeekdayName(int weekday) {
  const days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  if (weekday >= 1 && weekday <= 7) {
    return days[weekday - 1];
  }
  return '';
}

bool _isSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

String _formatDuration(int totalSeconds) {
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  if (hours > 0) {
    return '$hours小时$minutes分钟';
  }
  return '$minutes分钟';
}

String _formatDurationShort(int totalSeconds) {
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  if (hours > 0) {
    return '${hours}h${minutes}m';
  }
  return '${minutes}m';
}

String _getEncourageText(int totalSeconds) {
  if (totalSeconds < 30 * 60) {
    return '起步很棒，继续保持节奏！';
  }
  if (totalSeconds < 2 * 3600) {
    return '专注渐入佳境，加油！';
  }
  if (totalSeconds < 5 * 3600) {
    return '本周效率不错，稳步提升！';
  }
  if (totalSeconds < 10 * 3600) {
    return '高效专注的一周，继续冲！';
  }
  return '超级自律，向目标更进一步！';
}
