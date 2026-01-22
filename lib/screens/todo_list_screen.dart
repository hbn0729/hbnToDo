import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/todo_provider.dart';
import '../models/task.dart';
import '../widgets/task_card.dart';
import 'timer_screen.dart';

class TodoListScreen extends StatelessWidget {
  const TodoListScreen({super.key});

  String _formatDuration(int seconds) {
    Duration duration = Duration(seconds: seconds);
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  void _showTaskDialog(BuildContext context, {Task? task}) {
    final nameController = TextEditingController(text: task?.name ?? '');

    // Default or existing color
    int selectedColor = task?.color ?? 0xFF2196F3;

    // Expanded color palette
    final List<int> colors = [
      0xFF2196F3, // Blue
      0xFF4CAF50, // Green
      0xFFF44336, // Red
      0xFFFF9800, // Orange
      0xFF9C27B0, // Purple
      0xFFE91E63, // Pink
      0xFF009688, // Teal
      0xFF795548, // Brown
      0xFF607D8B, // Blue Grey
      0xFFFFEB3B, // Yellow
      0xFF3F51B5, // Indigo
      0xFF00BCD4, // Cyan
      0xFF8BC34A, // Light Green
      0xFFCDDC39, // Lime
      0xFFFFC107, // Amber
      0xFFFF5722, // Deep Orange
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(task == null ? '新建任务' : '编辑任务'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: '任务名称'),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                const Text('选择颜色:'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: colors.map((c) {
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedColor = c;
                        });
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: selectedColor == c
                              ? Border.all(color: Colors.black, width: 2)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final name = nameController.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('任务名称不能为空')));
                    return;
                  }

                  final provider = Provider.of<TodoProvider>(
                    context,
                    listen: false,
                  );
                  try {
                    if (task == null) {
                      await provider.addTask(name, color: selectedColor);
                    } else {
                      task.name = name;
                      task.color = selectedColor;
                      await provider.updateTask(task);
                    }
                    if (context.mounted) Navigator.of(ctx).pop();
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('保存失败: $e')));
                  }
                },
                child: const Text('保存'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('待办'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showTaskDialog(context),
          ),
        ],
      ),
      body: Consumer<TodoProvider>(
        builder: (ctx, provider, child) {
          final totalToday = provider.totalTodayDuration;
          final topTask = provider.topTaskToday;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '今日概览',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryCard(
                              label: '任务数量',
                              value: provider.tasks.length.toString(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SummaryCard(
                              label: '今日主任务',
                              value: topTask?.name ?? '暂无',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (provider.tasks.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '还没有任务',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () => _showTaskDialog(context),
                          child: const Text('新建任务'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate((ctx, i) {
                    final task = provider.tasks[i];
                    return TaskCard(
                      task: task,
                      todayDuration: provider.getTodayDuration(task.id),
                      onStart: () {
                        if (provider.activeTaskId != null &&
                            provider.activeTaskId != task.id) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('请先结束当前正在进行的任务')),
                          );
                          return;
                        }
                        if (provider.activeTaskId == null) {
                          provider.startTimer(task.id);
                        }
                        Navigator.of(context).pushNamed(TimerScreen.routeName);
                      },
                      onEdit: () => _showTaskDialog(context, task: task),
                      onDelete: () {
                        if (provider.activeTaskId == task.id) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('请先结束当前任务后再删除')),
                          );
                          return;
                        }
                        showDialog(
                          context: context,
                          builder: (dCtx) => AlertDialog(
                            title: const Text('删除任务'),
                            content: const Text('确定要删除吗？'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dCtx),
                                child: const Text('取消'),
                              ),
                              TextButton(
                                onPressed: () {
                                  provider.deleteTask(task.id);
                                  Navigator.pop(dCtx);
                                },
                                child: const Text(
                                  '删除',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  }, childCount: provider.tasks.length),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
