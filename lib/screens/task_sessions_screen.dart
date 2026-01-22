import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/task.dart';
import '../models/session.dart';
import '../providers/todo_provider.dart';

class TaskSessionsScreen extends StatelessWidget {
  final Task task;
  final DateTime date;

  const TaskSessionsScreen({super.key, required this.task, required this.date});

  String _formatTime(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    return DateFormat('HH:mm:ss').format(dt);
  }

  String _formatDuration(int seconds) {
    Duration duration = Duration(seconds: seconds);
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('yyyy-MM-dd').format(date);
    return Scaffold(
      appBar: AppBar(title: Text('${task.name} · $dateLabel')),
      body: FutureBuilder(
        future: Provider.of<TodoProvider>(
          context,
          listen: false,
        ).getSessionsForTaskOnDate(task.id, date),
        builder: (ctx, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || (snapshot.data as List<Session>).isEmpty) {
            return const Center(child: Text('这一天还没有记录'));
          }

          final sessions = snapshot.data as List<Session>;

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
            itemCount: sessions.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final session = sessions[i];
              return Card(
                child: ListTile(
                  title: Text(
                    '${_formatTime(session.startTime)} - ${_formatTime(session.endTime)}',
                  ),
                  subtitle: Text(
                    '时长 ${_formatDuration(session.durationSeconds)}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () async {
                      final provider = Provider.of<TodoProvider>(
                        context,
                        listen: false,
                      );
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (dCtx) => AlertDialog(
                          title: const Text('删除记录'),
                          content: const Text('确定要删除这条计时记录吗？'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dCtx, false),
                              child: const Text('取消'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(dCtx, true),
                              child: const Text(
                                '删除',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          ],
                        ),
                      );
                      if (confirm != true) return;
                      await provider.deleteSession(session.id);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('已删除')));
                      Navigator.of(context).pop();
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
