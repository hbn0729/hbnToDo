import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/todo_provider.dart';
import '../models/task.dart';

class TimerScreen extends StatelessWidget {
  static const routeName = '/timer';

  const TimerScreen({super.key});

  String _formatDuration(int seconds) {
    Duration duration = Duration(seconds: seconds);
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('专注计时'),
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Consumer<TodoProvider>(
        builder: (ctx, provider, child) {
          final taskId = provider.activeTaskId;
          if (taskId == null) {
            // If no task is running, we shouldn't be here (unless just ended)
            return const Center(child: Text('没有正在进行的任务'));
          }

          final task = provider.tasks.firstWhere(
            (t) => t.id == taskId,
            orElse: () => Task(id: '?', name: 'Unknown', createdAt: 0),
          );

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Color(task.color),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              task.name.isNotEmpty
                                  ? task.name[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '今日累计 ${_formatDuration(provider.getTodayDuration(taskId) + provider.currentSeconds)}',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: provider.isPaused
                                  ? const Color(0xFFFFEDD5)
                                  : const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              provider.isPaused ? '已暂停' : '进行中',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatDuration(provider.currentSeconds),
                            style: const TextStyle(
                              fontSize: 64,
                              fontWeight: FontWeight.w300,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '专注中，保持节奏',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: provider.isPaused
                            ? FilledButton.icon(
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('继续'),
                                onPressed: provider.resumeTimer,
                              )
                            : OutlinedButton.icon(
                                icon: const Icon(Icons.pause),
                                label: const Text('暂停'),
                                onPressed: provider.pauseTimer,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.stop),
                          label: const Text('结束'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFF97316),
                          ),
                          onPressed: () async {
                            final saved = await provider.stopTimer();
                            if (!context.mounted) return;
                            if (!saved) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('计时过短，未记录')),
                              );
                              Navigator.of(context).pop();
                              return;
                            }
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
