import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/session.dart';
import '../models/task.dart';

class ExcelIO {
  static String _formatRange(int startMillis, int endMillis) {
    final df = DateFormat('yyyy-MM-dd HH:mm');
    final start = DateTime.fromMillisecondsSinceEpoch(startMillis);
    final end = DateTime.fromMillisecondsSinceEpoch(endMillis);
    return "${df.format(start)} 至 ${df.format(end)}";
  }

  // Ceiling minutes, min 1
  static int minutesFromSecondsCeil(int seconds) {
    if (seconds <= 0) return 1;
    final mins = (seconds / 60).ceil();
    return mins < 1 ? 1 : mins;
  }

  static Future<File> exportSessionsToXlsx(List<Session> sessions, List<Task> tasks) async {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];

    // Header
    sheet.appendRow(['时间区间', '待办名称', '专注时长(分钟)', '状态']);

    final taskMap = {for (var t in tasks) t.id: t};

    for (final s in sessions) {
      final range = _formatRange(s.startTime, s.endTime);
      final taskName = taskMap[s.taskId]?.name ?? 'Unknown';
      final minutes = minutesFromSecondsCeil(s.durationSeconds);
      final status = '已完成';
      sheet.appendRow([range, taskName, minutes, status]);
    }

    final bytes = excel.encode();
    final dir = await getApplicationDocumentsDirectory();
    final fileName = 'listtodo-export-${DateTime.now().toIso8601String().replaceAll(':', '-')}.xlsx';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes!);
    return file;
  }

  /// Try to copy exported file to platform Downloads directory. Returns copied File or null if not available.
  static Future<File?> copyToDownloads(File file) async {
    try {
      // On some platforms path_provider has getDownloadsDirectory
      try {
        final downloadsDir = await getDownloadsDirectory();
        if (downloadsDir == null) return null;
        final dest = File('${downloadsDir.path}/${file.uri.pathSegments.last}');
        return await file.copy(dest.path);
      } catch (_) {
        return null;
      }
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> importSessionsFromXlsx() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (result == null || result.files.isEmpty) return [];

    final file = File(result.files.single.path!);
    final bytes = await file.readAsBytes();
    final excel = Excel.decodeBytes(bytes);
    final tableKey = excel.tables.keys.first;
    if (tableKey == null) return [];
    final sheet = excel.tables[tableKey]!;
    final rows = sheet.rows;
    final out = <Map<String, dynamic>>[];

    // Expect header in first row
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 4) continue; // skip
      final range = r[0]?.value?.toString() ?? '';
      final name = r[1]?.value?.toString() ?? '';
      final minutesCell = r[2]?.value;
      final status = r[3]?.value?.toString() ?? '';

      // parse range: 'YYYY-MM-DD HH:mm 至 YYYY-MM-DD HH:mm'
      final parts = range.split(RegExp(r'\s*至\s*'));
      if (parts.length != 2) continue;
      try {
        final df = DateFormat('yyyy-MM-dd HH:mm');
        final start = df.parse(parts[0]);
        final end = df.parse(parts[1]);
        final minutes = int.tryParse(minutesCell.toString()) ?? 0;
        out.add({
          'range': range,
          'startMillis': start.millisecondsSinceEpoch,
          'endMillis': end.millisecondsSinceEpoch,
          'name': name,
          'minutes': minutes,
          'status': status,
        });
      } catch (_) {
        // skip malformed
        continue;
      }
    }

    return out;
  }
}
