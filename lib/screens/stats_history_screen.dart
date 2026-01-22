import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/session.dart';
import '../models/task.dart';
import '../providers/todo_provider.dart';

class StatsHistoryScreen extends StatefulWidget {
  const StatsHistoryScreen({super.key});

  @override
  State<StatsHistoryScreen> createState() => _StatsHistoryScreenState();
}

class _StatsHistoryScreenState extends State<StatsHistoryScreen> {
  DateTime _selectedDate = DateTime.now();

  String _formatTime(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    return DateFormat('HH:mm').format(dt);
  }

  String _formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);

    if (duration.inSeconds <= 59) {
      return "${duration.inSeconds}秒";
    }

    if (duration.inMinutes <= 59) {
      final mins = duration.inMinutes;
      final secs = duration.inSeconds.remainder(60);
      return "${mins}分钟${secs}秒";
    }

    final hours = duration.inHours;
    final mins = duration.inMinutes.remainder(60);
    final secs = duration.inSeconds.remainder(60);
    return "${hours}小时${mins}分钟${secs}秒";
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('yyyy-MM-dd');
    final dateLabel = df.format(_selectedDate);

    return Scaffold(
      appBar: AppBar(title: Text('历史记录 · $dateLabel')),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Card(
                child: CalendarDatePicker(
                  initialDate: _selectedDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  onDateChanged: (date) {
                    setState(() {
                      _selectedDate = DateTime(date.year, date.month, date.day);
                    });
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            flex: 7,
            child: _HistoryList(
              date: _selectedDate,
              formatTime: _formatTime,
              formatDuration: _formatDuration,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  final DateTime date;
  final String Function(int) formatTime;
  final String Function(int) formatDuration;

  const _HistoryList({
    required this.date,
    required this.formatTime,
    required this.formatDuration,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TodoProvider>(context, listen: false);
    final tasks = provider.tasks;
    final taskMap = <String, Task>{for (final t in tasks) t.id: t};

    return FutureBuilder<List<Session>>(
      future: provider.getSessionsForDate(date),
      builder: (ctx, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(child: Text('这一天还没有记录'));
        }

        final sessions = [...snapshot.data!];
        sessions.sort((a, b) => b.endTime.compareTo(a.endTime));

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          itemCount: sessions.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (ctx, i) {
            final session = sessions[i];
            final task = taskMap[session.taskId];
            final taskColor = task != null
                ? Color(task.color)
                : Theme.of(context).colorScheme.primary;
            final taskName = task?.name ?? '已删除任务';

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 72,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          formatTime(session.startTime),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: const Color(0xFFE2E8F0),
                          ),
                        ),
                        Text(
                          formatTime(session.endTime),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Card(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border(
                            left: BorderSide(color: taskColor, width: 4),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              taskName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              formatDuration(session.durationSeconds),
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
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
