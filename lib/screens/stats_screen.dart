
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../providers/todo_provider.dart';
import '../models/task.dart';
import 'task_sessions_screen.dart';

enum StatsRange { day, week, month, custom }

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsRange _rangeType = StatsRange.day;
  DateTime _anchorDate = DateTime.now();
  DateTime _customStartDate = DateTime.now();
  DateTime _customEndDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _updateStats());
  }

  void _updateStats() {
    final range = _calculateRange();
    Provider.of<TodoProvider>(context, listen: false)
        .loadStatsRange(range.start, range.end);
  }

  DateTimeRange _calculateRange() {
    final date = _anchorDate;
    final now = DateTime(date.year, date.month, date.day);
    
    switch (_rangeType) {
      case StatsRange.day:
        final end = now.add(const Duration(hours: 23, minutes: 59, seconds: 59));
        return DateTimeRange(start: now, end: end);
      case StatsRange.week:
        // Week starts on Monday
        final weekDay = now.weekday; // Mon=1
        final start = now.subtract(Duration(days: weekDay - 1));
        final end = start.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
        return DateTimeRange(start: start, end: end);
      case StatsRange.month:
        final start = DateTime(now.year, now.month, 1);
        final nextMonth = DateTime(now.year, now.month + 1, 1);
        final end = nextMonth.subtract(const Duration(seconds: 1));
        return DateTimeRange(start: start, end: end);
      case StatsRange.custom:
        final start = DateTime(_customStartDate.year, _customStartDate.month, _customStartDate.day);
        final end = DateTime(_customEndDate.year, _customEndDate.month, _customEndDate.day, 23, 59, 59);
        return DateTimeRange(start: start, end: end);
    }
  }

  // Specific logic for label inside chart or display
  String _formatLabel(int seconds) {
    if (seconds < 3600) {
      return "${(seconds / 60).toStringAsFixed(0)}分钟";
    }
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    return "$hours小时$minutes分钟";
  }

  String _formatHms(int seconds) {
    Duration duration = Duration(seconds: seconds);
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  // Navigation Logic
  void _shiftRange(int offset) {
    setState(() {
      if (_rangeType == StatsRange.month) {
        _anchorDate = DateTime(_anchorDate.year, _anchorDate.month + offset, _anchorDate.day);
      } else if (_rangeType == StatsRange.week) {
        _anchorDate = _anchorDate.add(Duration(days: offset * 7));
      } else {
        _anchorDate = _anchorDate.add(Duration(days: offset));
      }
    });
    _updateStats();
  }

  Future<void> _pickCustomRange() async {
     final picked = await showDateRangePicker(
       context: context, 
       firstDate: DateTime(2020), 
       lastDate: DateTime.now().add(const Duration(days: 365)),
       initialDateRange: DateTimeRange(start: _customStartDate, end: _customEndDate),
     );
     if (picked != null) {
       setState(() {
         _customStartDate = picked.start;
         _customEndDate = picked.end;
         _rangeType = StatsRange.custom; // Enforce custom type
       });
       _updateStats();
     }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('统计'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Consumer<TodoProvider>(
        builder: (ctx, provider, child) {
          final statsMap = provider.statsDurations;
          final totalSeconds = provider.statsTotalDuration;
          final tasks = provider.tasks;

          // Prepare list
          final List<_StatItem> activeItems = [];
          for (var task in tasks) {
            final duration = statsMap[task.id] ?? 0;
            if (duration > 0) {
              activeItems.add(_StatItem(task, duration));
            }
          }
          
          // Sort by duration descending (Req 3)
          activeItems.sort((a, b) => b.duration.compareTo(a.duration));

          // Filter for chart (Req 1: exclude < 5 mins / 300s)
          final chartItems = activeItems.where((i) => i.duration >= 300).toList();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildRangeControls(),
                const SizedBox(height: 12),
                _buildRangeDisplay(),
                const SizedBox(height: 12),
                _buildSummaryCard(totalSeconds, activeItems.length),
                const SizedBox(height: 20),
                
                if (chartItems.isNotEmpty)
                  SizedBox(
                    height: 300,
                    child: Stack(
                      children: [
                        RepaintBoundary(
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 60,
                              sections: chartItems.map((item) {
                                return PieChartSectionData(
                                  color: Color(item.task.color),
                                  value: item.duration.toDouble(),
                                  title: _formatLabel(item.duration),
                                  radius: 60,
                                  titleStyle: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  badgeWidget: _buildBadge(item.task.name),
                                  badgePositionPercentageOffset: 1.3,
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('总时长'),
                              Text(
                                _formatHms(totalSeconds),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              )
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                   SizedBox(
                     height: 200, 
                     child: Center(
                       child: Text(activeItems.isEmpty ? '该时段无数据' : '数据不足以显示图表(<5分钟)'),
                     ),
                   ),

                const SizedBox(height: 30),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '任务明细 (按时长排序)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 10),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: activeItems.length,
                  itemBuilder: (ctx, i) {
                    final item = activeItems[i];
                    final percent = totalSeconds > 0 
                        ? (item.duration / totalSeconds * 100).toStringAsFixed(1)
                        : "0.0";
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Color(item.task.color),
                        radius: 8,
                      ),
                      title: Text(item.task.name),
                      trailing: Text('${_formatHms(item.duration)} ($percent%)'),
                      onTap: () {
                        // Pass current range to detail screen if possible,
                        // otherwise it defaults to today or we need to update it.
                        // Existing screen takes 'date'. Might need update for ranges, 
                        // but user didn't ask to update detail screen logic, just stats logic.
                        // We will pass Anchor Date for now.
                         Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TaskSessionsScreen(task: item.task, date: _anchorDate),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
  
  Widget _buildBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(26),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 10, color: Colors.black87),
      ),
    );
  }

  Widget _buildRangeControls() {
    return ToggleButtons(
      isSelected: [
        _rangeType == StatsRange.day,
        _rangeType == StatsRange.week,
        _rangeType == StatsRange.month,
        _rangeType == StatsRange.custom,
      ],
      onPressed: (index) {
        setState(() {
          if (index == 0) _rangeType = StatsRange.day;
          if (index == 1) _rangeType = StatsRange.week;
          if (index == 2) _rangeType = StatsRange.month;
          if (index == 3) {
             _rangeType = StatsRange.custom;
             _pickCustomRange();
          } else {
            _updateStats();
          }
        });
      },
      borderRadius: BorderRadius.circular(8),
      constraints: const BoxConstraints(minHeight: 36, minWidth: 60),
      children: const [
        Text('日'),
        Text('周'),
        Text('月'),
        Text('自定义'),
      ],
    );
  }

  Widget _buildRangeDisplay() {
    if (_rangeType == StatsRange.custom) {
      final start = DateFormat('yyyy-MM-dd').format(_customStartDate);
      final end = DateFormat('yyyy-MM-dd').format(_customEndDate);
      return InkWell(
        onTap: _pickCustomRange,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.date_range),
            const SizedBox(width: 8),
            Text("$start 至 $end", style: const TextStyle(fontSize: 16)),
          ],
        ),
      );
    }
    
    String label = "";
    final df = DateFormat('yyyy-MM-dd');
    if (_rangeType == StatsRange.day) {
      label = df.format(_anchorDate);
    } else if (_rangeType == StatsRange.week) {
        final start = _anchorDate.subtract(Duration(days: _anchorDate.weekday - 1));
        final end = start.add(const Duration(days: 6));
        label = "${df.format(start)} ~ ${df.format(end)}";
    } else if (_rangeType == StatsRange.month) {
       label = DateFormat('yyyy年MM月').format(_anchorDate);
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(onPressed: () => _shiftRange(-1), icon: const Icon(Icons.chevron_left)),
        Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        IconButton(onPressed: () => _shiftRange(1), icon: const Icon(Icons.chevron_right)),
      ],
    );
  }

  Widget _buildSummaryCard(int totalSeconds, int taskCount) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.secondaryContainer.withAlpha(77),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
               children: [
                 const Text('总专注时长'),
                 const SizedBox(height: 4),
                 Text(_formatHms(totalSeconds), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
               ],
            ),
             Column(
               children: [
                 const Text('活跃任务数'),
                 const SizedBox(height: 4),
                 Text(taskCount.toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
               ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem {
  final Task task;
  final int duration;
  _StatItem(this.task, this.duration);
}
