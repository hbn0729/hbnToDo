import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../providers/todo_provider.dart';
import '../utils/excel_io.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/session.dart';
import '../models/task.dart';
import 'task_sessions_screen.dart';
import 'stats_history_screen.dart';
import 'weekly_overview_screen.dart';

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
  final GlobalKey _moreKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _updateStats());
  }

  Future<void> _showImportErrors(List<dynamic> errors) async {
    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('导入解析错误'),
          content: SizedBox(
            width: double.maxFinite,
            height: 320,
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: errors.length,
                    itemBuilder: (c, i) {
                      final e = errors[i];
                      final row = e['row']?.toString() ?? '?';
                      final reason = e['reason']?.toString() ?? '';
                      final raw = e['raw']?.toString() ?? '';
                      return ListTile(
                        title: Text('第 $row 行 — $reason'),
                        subtitle: raw.isNotEmpty
                            ? Text(
                                raw,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('关闭'),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        try {
                          final report = await ExcelIO.saveErrorsReport(errors);
                          // offer share or show path
                          final action = await showModalBottomSheet<String>(
                            context: context,
                            builder: (sheetCtx) {
                              return SafeArea(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListTile(
                                      title: const Text('错误报告已生成'),
                                      subtitle: Text(report.path),
                                    ),
                                    ListTile(
                                      leading: const Icon(Icons.open_in_new),
                                      title: const Text('打开所在文件夹'),
                                      onTap: () =>
                                          Navigator.of(sheetCtx).pop('open'),
                                    ),
                                    ListTile(
                                      leading: const Icon(Icons.share),
                                      title: const Text('分享错误报告'),
                                      onTap: () =>
                                          Navigator.of(sheetCtx).pop('share'),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                ),
                              );
                            },
                          );

                          if (action == 'share') {
                            try {
                              if (!kIsWeb) {
                                await Share.shareXFiles([
                                  XFile(report.path),
                                ], text: 'Listtodo import errors');
                              } else {
                                await Share.share(
                                  'Listtodo import errors: ${report.path}',
                                );
                              }
                            } catch (_) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('分享失败')),
                              );
                            }
                          } else if (action == 'open') {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('错误报告位置: ${report.path}')),
                            );
                          }
                        } catch (ex) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('生成错误报告失败')),
                          );
                        }
                      },
                      child: const Text('下载错误报告'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _updateStats() {
    final range = _calculateRange();
    Provider.of<TodoProvider>(
      context,
      listen: false,
    ).loadStatsRange(range.start, range.end);
  }

  void _openHeatmapDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _HeatmapDialog(),
    );
  }

  DateTimeRange _calculateRange() {
    final date = _anchorDate;
    final now = DateTime(date.year, date.month, date.day);

    switch (_rangeType) {
      case StatsRange.day:
        final end = now.add(
          const Duration(hours: 23, minutes: 59, seconds: 59),
        );
        return DateTimeRange(start: now, end: end);
      case StatsRange.week:
        // Week starts on Monday
        final weekDay = now.weekday; // Mon=1
        final start = now.subtract(Duration(days: weekDay - 1));
        final end = start.add(
          const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
        );
        return DateTimeRange(start: start, end: end);
      case StatsRange.month:
        final start = DateTime(now.year, now.month, 1);
        final nextMonth = DateTime(now.year, now.month + 1, 1);
        final end = nextMonth.subtract(const Duration(seconds: 1));
        return DateTimeRange(start: start, end: end);
      case StatsRange.custom:
        final start = DateTime(
          _customStartDate.year,
          _customStartDate.month,
          _customStartDate.day,
        );
        final end = DateTime(
          _customEndDate.year,
          _customEndDate.month,
          _customEndDate.day,
          23,
          59,
          59,
        );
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
        _anchorDate = DateTime(
          _anchorDate.year,
          _anchorDate.month + offset,
          _anchorDate.day,
        );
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
      initialDateRange: DateTimeRange(
        start: _customStartDate,
        end: _customEndDate,
      ),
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
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () async {
              final selected = await showMenu<String>(
                context: context,
                position: RelativeRect.fromLTRB(1000, 80, 8, 0),
                items: [
                  const PopupMenuItem(value: 'export', child: Text('导出数据')),
                  const PopupMenuItem(value: 'import', child: Text('导入数据')),
                ],
              );

              if (selected == 'export') {
                // fire export flow
                _onExport();
              }

              if (selected == 'import') {
                _onImport();
              }
            },
          ),
        ],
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
          final chartItems = activeItems
              .where((i) => i.duration >= 300)
              .toList();

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              children: [
                _buildRangeControls(),
                const SizedBox(height: 12),
                _buildRangeDisplay(),
                const SizedBox(height: 12),
                _buildSummaryCard(totalSeconds, activeItems.length),
                const SizedBox(height: 16),

                if (chartItems.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 260,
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
                                          badgeWidget: _buildBadge(
                                            item.task.name,
                                          ),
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Card(
                    child: SizedBox(
                      height: 140,
                      child: Center(
                        child: Text(
                          activeItems.isEmpty ? '该时段无数据' : '数据不足以显示图表(<5分钟)',
                        ),
                      ),
                    ),
                  ),

                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
                    child: _buildMoreMenu(),
                  ),
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '任务明细 (按时长排序)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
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
                        ? (item.duration / totalSeconds * 100).toStringAsFixed(
                            1,
                          )
                        : "0.0";
                    return Card(
                      child: ListTile(
                        leading: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Color(item.task.color),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        title: Text(
                          item.task.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: Text(
                          '${_formatHms(item.duration)} ($percent%)',
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TaskSessionsScreen(
                                task: item.task,
                                date: _anchorDate,
                              ),
                            ),
                          );
                        },
                      ),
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

  Future<void> _onExport() async {
    final provider = Provider.of<TodoProvider>(context, listen: false);
    final range = _calculateRange();
    final sessions = await provider.getSessionsInRange(range.start, range.end);
    final tasks = provider.tasks;
    try {
      final file = await ExcelIO.exportSessionsToXlsx(sessions, tasks);
      // Offer to copy to Downloads or share
      final copied = await ExcelIO.copyToDownloads(file);
      if (copied != null) {
        final action = await showModalBottomSheet<String>(
          context: context,
          builder: (ctx) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text('导出成功'),
                    subtitle: Text('已保存: ${copied.path}'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.open_in_new),
                    title: const Text('打开所在文件夹'),
                    onTap: () => Navigator.of(ctx).pop('open'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.share),
                    title: const Text('分享文件'),
                    onTap: () => Navigator.of(ctx).pop('share'),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );

        if (action == 'share') {
          try {
            if (!kIsWeb) {
              await Share.shareXFiles([
                XFile(copied.path),
              ], text: 'Listtodo export');
            } else {
              // fallback
              await Share.share('Listtodo export: ${copied.path}');
            }
          } catch (_) {}
        }
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Exported to ${file.path}')));
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Export failed')));
    }
  }

  Future<void> _onImport() async {
    try {
      final result = await ExcelIO.importSessionsFromXlsx();
      final rows = result['rows'] as List<dynamic>;
      final errors = result['errors'] as List<dynamic>;

      if ((rows.isEmpty) && errors.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No file selected')));
        return;
      }

      if (rows.isEmpty && errors.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid rows found in file')),
        );
        // show simple error count
        await showDialog(
          context: context,
          builder: (_) {
            return AlertDialog(
              title: const Text('导入错误'),
              content: Text('解析失败 ${errors.length} 行，请检查文件格式'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
        return;
      }
      // Ask user how to handle missing task names and duplicates
      final action = await showModalBottomSheet<Map<String, bool>>(
        context: context,
        builder: (ctx) {
          bool createMissing = true;
          bool skipDuplicates = true;
          return StatefulBuilder(
            builder: (c, setState) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Import Options',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        title: const Text('Create missing tasks automatically'),
                        value: createMissing,
                        onChanged: (v) =>
                            setState(() => createMissing = v ?? true),
                      ),
                      CheckboxListTile(
                        title: const Text(
                          'Skip duplicate sessions (same task & time)',
                        ),
                        value: skipDuplicates,
                        onChanged: (v) =>
                            setState(() => skipDuplicates = v ?? true),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop({
                          'createMissing': createMissing,
                          'skipDuplicates': skipDuplicates,
                        }),
                        child: const Text('Continue Import'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );

      if (action == null) return;

      final provider = Provider.of<TodoProvider>(context, listen: false);
      // cast rows to proper type
      final parsedRows = (rows as List).cast<Map<String, dynamic>>();
      final res = await provider.importSessions(
        parsedRows,
        createMissingTask: action['createMissing'] ?? true,
        skipDuplicate: action['skipDuplicates'] ?? true,
      );
      // Show import report and errors
      final imported = res['imported'] ?? 0;
      final createdTasks = res['createdTasks'] ?? 0;
      final skippedMissing = res['skippedMissingTask'] ?? 0;
      final skippedDuplicate = res['skippedDuplicate'] ?? 0;

      await showDialog(
        context: context,
        builder: (_) {
          return AlertDialog(
            title: const Text('导入完成'),
            content: Text(
              '导入 $imported 行，创建 $createdTasks 个任务，跳过缺失 $skippedMissing 行，跳过重复 $skippedDuplicate 行。' +
                  (errors.isNotEmpty
                      ? '\n解析错误 ${errors.length} 行，可查看错误详情。'
                      : ''),
            ),
            actions: [
              if (errors.isNotEmpty)
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    // delay to avoid showDialog called while previous is closing
                    Future.microtask(() => _showImportErrors(errors));
                  },
                  child: const Text('查看错误详情'),
                ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('确定'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Import failed')));
    }
  }

  Widget _buildBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 10, color: Color(0xFF0F172A)),
      ),
    );
  }

  Widget _buildMoreMenu() {
    return FilledButton.tonalIcon(
      key: _moreKey,
      onPressed: () async {
        final selected = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (context) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('查看历史记录'),
                    onTap: () => Navigator.of(context).pop('history'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.grid_view_rounded),
                    title: const Text('查看热力图'),
                    onTap: () => Navigator.of(context).pop('heatmap'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.view_week_outlined),
                    title: const Text('查看一周总结'),
                    onTap: () => Navigator.of(context).pop('weekly'),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        );

        if (selected == null) return;
        if (selected == 'history') {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const StatsHistoryScreen()));
          return;
        }

        if (selected == 'heatmap') {
          _openHeatmapDialog();
          return;
        }

        if (selected == 'weekly') {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const WeeklyOverviewScreen()),
          );
          return;
        }
      },
      icon: const Icon(Icons.expand_more),
      label: const Text('查看专注记录'),
    );
  }

  Widget _buildRangeControls() {
    return SegmentedButton<StatsRange>(
      segments: const [
        ButtonSegment(value: StatsRange.day, label: Text('日')),
        ButtonSegment(value: StatsRange.week, label: Text('周')),
        ButtonSegment(value: StatsRange.month, label: Text('月')),
        ButtonSegment(value: StatsRange.custom, label: Text('自定义')),
      ],
      selected: {_rangeType},
      onSelectionChanged: (value) {
        final selected = value.first;
        setState(() {
          _rangeType = selected;
        });
        if (selected == StatsRange.custom) {
          _pickCustomRange();
          return;
        }
        _updateStats();
      },
    );
  }

  Widget _buildRangeDisplay() {
    if (_rangeType == StatsRange.custom) {
      final start = DateFormat('yyyy-MM-dd').format(_customStartDate);
      final end = DateFormat('yyyy-MM-dd').format(_customEndDate);
      return InkWell(
        onTap: _pickCustomRange,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.date_range, size: 18),
                const SizedBox(width: 8),
                Text(
                  "$start 至 $end",
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    String label = "";
    final df = DateFormat('yyyy-MM-dd');
    if (_rangeType == StatsRange.day) {
      label = df.format(_anchorDate);
    } else if (_rangeType == StatsRange.week) {
      final start = _anchorDate.subtract(
        Duration(days: _anchorDate.weekday - 1),
      );
      final end = start.add(const Duration(days: 6));
      label = "${df.format(start)} ~ ${df.format(end)}";
    } else if (_rangeType == StatsRange.month) {
      label = DateFormat('yyyy年MM月').format(_anchorDate);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: () => _shiftRange(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            IconButton(
              onPressed: () => _shiftRange(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(int totalSeconds, int taskCount) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '总专注时长',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatHms(totalSeconds),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '活跃任务数',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    taskCount.toString(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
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

class _HeatmapDialog extends StatefulWidget {
  const _HeatmapDialog();

  @override
  State<_HeatmapDialog> createState() => _HeatmapDialogState();
}

class _HeatmapDialogState extends State<_HeatmapDialog> {
  late DateTime _monthAnchor;
  bool _showYear = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monthAnchor = DateTime(now.year, now.month, 1);
  }

  DateTimeRange _currentRange() {
    if (_showYear) {
      final start = DateTime(_monthAnchor.year, 1, 1);
      final end = DateTime(_monthAnchor.year, 12, 31);
      return DateTimeRange(start: start, end: end);
    }

    final start = DateTime(_monthAnchor.year, _monthAnchor.month, 1);
    final end = DateTime(_monthAnchor.year, _monthAnchor.month + 1, 0);
    return DateTimeRange(start: start, end: end);
  }

  void _shiftPeriod(int offset) {
    setState(() {
      if (_showYear) {
        _monthAnchor = DateTime(
          _monthAnchor.year + offset,
          _monthAnchor.month,
          1,
        );
      } else {
        _monthAnchor = DateTime(
          _monthAnchor.year,
          _monthAnchor.month + offset,
          1,
        );
      }
    });
  }

  void _toggleViewMode() {
    setState(() {
      _showYear = !_showYear;
    });
  }

  Map<DateTime, int> _aggregateByDay(List<Session> sessions) {
    final result = <DateTime, int>{};
    for (final session in sessions) {
      final end = DateTime.fromMillisecondsSinceEpoch(session.endTime);
      final dayKey = DateTime(end.year, end.month, end.day);
      result[dayKey] = (result[dayKey] ?? 0) + session.durationSeconds;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TodoProvider>(context, listen: false);
    final range = _currentRange();
    final monthLabel = DateFormat('yyyy-MM').format(_monthAnchor);
    final yearLabel = DateFormat('yyyy').format(_monthAnchor);
    final theme = Theme.of(context);

    final maxDialogHeight = MediaQuery.of(context).size.height * 0.85;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxDialogHeight),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '热力图',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: () => _shiftPeriod(-1),
                    icon: const Icon(Icons.chevron_left),
                    tooltip: _showYear ? '上一年' : '上个月',
                  ),
                  Text(
                    _showYear ? '$yearLabel 年' : monthLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.black54,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _shiftPeriod(1),
                    icon: const Icon(Icons.chevron_right),
                    tooltip: _showYear ? '下一年' : '下个月',
                  ),
                ],
              ),
              Align(
                alignment: Alignment.center,
                child: TextButton.icon(
                  onPressed: _toggleViewMode,
                  icon: Icon(
                    _showYear ? Icons.calendar_month : Icons.grid_view,
                  ),
                  label: Text(_showYear ? '切换到月视图' : '查看年度'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.6,
                child: FutureBuilder<List<Session>>(
                  future: provider.getSessionsInRange(range.start, range.end),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final sessions = snapshot.data ?? [];
                    final durations = _aggregateByDay(sessions);

                    if (_showYear) {
                      return _YearHeatmap(
                        year: _monthAnchor.year,
                        durations: durations,
                        baseColor: theme.colorScheme.primary,
                      );
                    }

                    return _MonthHeatmap(
                      monthAnchor: _monthAnchor,
                      durations: durations,
                      baseColor: theme.colorScheme.primary,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthHeatmap extends StatelessWidget {
  final DateTime monthAnchor;
  final Map<DateTime, int> durations;
  final Color baseColor;

  const _MonthHeatmap({
    required this.monthAnchor,
    required this.durations,
    required this.baseColor,
  });

  int _maxSecondsForMonth() {
    var maxSeconds = 0;
    durations.forEach((date, seconds) {
      if (date.year == monthAnchor.year && date.month == monthAnchor.month) {
        maxSeconds = max(maxSeconds, seconds);
      }
    });
    return maxSeconds;
  }

  String _formatHours(int seconds) {
    if (seconds <= 0) return '';
    final hours = seconds / 3600;
    if (hours >= 10) {
      return '${hours.toStringAsFixed(0)}h';
    }
    return '${hours.toStringAsFixed(1)}h';
  }

  Color _resolveColor(double t) {
    if (t <= 0) return Colors.transparent;
    final start = baseColor.withOpacity(0.35);
    final end = Color.alphaBlend(Colors.black.withOpacity(0.4), baseColor);
    return Color.lerp(start, end, t)!;
  }

  @override
  Widget build(BuildContext context) {
    final year = monthAnchor.year;
    final month = monthAnchor.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstWeekday = DateTime(year, month, 1).weekday; // Mon=1
    final leadingEmpty = firstWeekday - 1;
    final totalCells = leadingEmpty + daysInMonth;
    final rows = (totalCells / 7).ceil();
    final maxSeconds = _maxSecondsForMonth();

    final items = List<DateTime?>.generate(rows * 7, (index) {
      if (index < leadingEmpty) return null;
      final day = index - leadingEmpty + 1;
      if (day > daysInMonth) return null;
      return DateTime(year, month, day);
    });

    const cross = 8.0;
    const main = 12.0;
    const innerGap = 6.0; // gap between box and date label inside each cell
    const dateHeight = 14.0; // estimated height for date text

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth;
        final cellWidth = (contentWidth - cross * (7 - 1)) / 7;
        final boxSize = cellWidth; // square box inside each cell
        final itemHeight =
            boxSize + innerGap + dateHeight; // desired height per grid item
        final childAspectRatio = cellWidth / itemHeight;

        final gridHeight = rows * itemHeight + (rows - 1) * main;

        return SizedBox(
          height: gridHeight,
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: cross,
              mainAxisSpacing: main,
              childAspectRatio: childAspectRatio,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final date = items[index];
              if (date == null) return const SizedBox.shrink();

              final seconds = durations[date] ?? 0;
              final intensity = maxSeconds == 0
                  ? 0.0
                  : (seconds / maxSeconds).clamp(0.0, 1.0);
              final bgColor = _resolveColor(intensity);
              final label = _formatHours(seconds);

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: boxSize,
                    height: boxSize,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: label.isEmpty
                          ? const SizedBox.shrink()
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: innerGap),
                  SizedBox(
                    height: dateHeight,
                    child: Center(
                      child: Text(
                        date.day.toString(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _YearHeatmap extends StatelessWidget {
  final int year;
  final Map<DateTime, int> durations;
  final Color baseColor;

  const _YearHeatmap({
    required this.year,
    required this.durations,
    required this.baseColor,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        final month = index + 1;
        return _MiniMonthHeatmap(
          monthAnchor: DateTime(year, month, 1),
          durations: durations,
          baseColor: baseColor,
        );
      },
    );
  }
}

class _MiniMonthHeatmap extends StatelessWidget {
  final DateTime monthAnchor;
  final Map<DateTime, int> durations;
  final Color baseColor;

  const _MiniMonthHeatmap({
    required this.monthAnchor,
    required this.durations,
    required this.baseColor,
  });

  int _maxSecondsForMonth() {
    var maxSeconds = 0;
    durations.forEach((date, seconds) {
      if (date.year == monthAnchor.year && date.month == monthAnchor.month) {
        maxSeconds = max(maxSeconds, seconds);
      }
    });
    return maxSeconds;
  }

  Color _resolveColor(double t) {
    if (t <= 0) return Colors.transparent;
    final start = baseColor.withOpacity(0.3);
    final end = Color.alphaBlend(Colors.black.withOpacity(0.4), baseColor);
    return Color.lerp(start, end, t)!;
  }

  @override
  Widget build(BuildContext context) {
    final year = monthAnchor.year;
    final month = monthAnchor.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstWeekday = DateTime(year, month, 1).weekday;
    final leadingEmpty = firstWeekday - 1;
    final totalCells = leadingEmpty + daysInMonth;
    final rows = (totalCells / 7).ceil();
    final maxSeconds = _maxSecondsForMonth();

    final items = List<DateTime?>.generate(rows * 7, (index) {
      if (index < leadingEmpty) return null;
      final day = index - leadingEmpty + 1;
      if (day > daysInMonth) return null;
      return DateTime(year, month, day);
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 2.0;
        final cell = (constraints.maxWidth - spacing * 6) / 7;
        final gridHeight = rows * cell + spacing * (rows - 1);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('MM').format(monthAnchor),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: gridHeight,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: spacing,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final date = items[index];
                  if (date == null) {
                    return const SizedBox.shrink();
                  }

                  final seconds = durations[date] ?? 0;
                  final intensity = maxSeconds == 0
                      ? 0.0
                      : (seconds / maxSeconds).clamp(0.0, 1.0);
                  final bgColor = _resolveColor(intensity);

                  return Container(
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: Colors.grey.shade300,
                        width: 0.6,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
