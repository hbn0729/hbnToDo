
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
        title: const Text('正在学习'),
        automaticallyImplyLeading: false, // Don't allow simple back button without handling
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            // Just go back, let timer run in background
            Navigator.of(context).pop();
          },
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

          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  task.name,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  '今日累计: ${_formatDuration(provider.getTodayDuration(taskId) + provider.currentSeconds)}',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey),
                ),
                const SizedBox(height: 50),
                Text(
                  _formatDuration(provider.currentSeconds),
                  style: const TextStyle(
                    fontSize: 64, 
                    fontWeight: FontWeight.w200, 
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 60),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (provider.isPaused)
                      ElevatedButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('继续'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                        ),
                        onPressed: () {
                          provider.resumeTimer();
                        },
                      )
                    else
                      ElevatedButton.icon(
                        icon: const Icon(Icons.pause),
                        label: const Text('暂停'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                          backgroundColor: Colors.orange.shade100,
                        ),
                        onPressed: () {
                          provider.pauseTimer();
                        },
                      ),
                    const SizedBox(width: 24),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.stop),
                      label: const Text('结束'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                        backgroundColor: Colors.red.shade100,
                        foregroundColor: Colors.red.shade900,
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
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
