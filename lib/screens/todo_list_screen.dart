
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/todo_provider.dart';
import '../models/task.dart';
import '../widgets/task_card.dart';
import 'timer_screen.dart';

class TodoListScreen extends StatelessWidget {
  const TodoListScreen({super.key});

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
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('任务名称不能为空')),
                    );
                    return;
                  }

                  final provider = Provider.of<TodoProvider>(context, listen: false);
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
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('保存失败: $e')),
                    );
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
        title: const Text('待办列表'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Consumer<TodoProvider>(
        builder: (ctx, provider, child) {
          if (provider.tasks.isEmpty) {
            return const Center(child: Text('没有任务，点击右下角添加'));
          }
          return ListView.builder(
            itemCount: provider.tasks.length,
            itemBuilder: (ctx, i) {
              final task = provider.tasks[i];
              return TaskCard(
                task: task,
                todayDuration: provider.getTodayDuration(task.id),
                onStart: () {
                  if (provider.activeTaskId != null && provider.activeTaskId != task.id) {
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
                        TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('取消')),
                        TextButton(
                          onPressed: () {
                            provider.deleteTask(task.id);
                            Navigator.pop(dCtx);
                          },
                          child: const Text('删除', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showTaskDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}
