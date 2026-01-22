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

  /// Parse a time range string like "2026-01-21 17:21 至 2026-01-21 17:54"
  /// Returns a tuple (start, end) or null if cannot parse.
  static List<DateTime?>? parseRange(String rangeRaw) {
    if (rangeRaw.trim().isEmpty) return null;
    final parts = rangeRaw.split(
      RegExp(r'\s*(?:至|to)\s*', caseSensitive: false),
    );
    if (parts.length != 2) return null;

    DateTime? start;
    DateTime? end;
    final patterns = [
      'yyyy-MM-dd HH:mm:ss',
      'yyyy-MM-dd HH:mm',
      'yyyy/MM/dd HH:mm:ss',
      'yyyy/MM/dd HH:mm',
    ];
    bool parsed = false;
    for (final p in patterns) {
      try {
        final df = DateFormat(p);
        start = df.parseLoose(parts[0]);
        end = df.parseLoose(parts[1]);
        parsed = true;
        break;
      } catch (_) {}
    }

    if (!parsed) {
      try {
        start = DateTime.parse(parts[0]);
        end = DateTime.parse(parts[1]);
        parsed = true;
      } catch (_) {}
    }

    if (!parsed || start == null || end == null) return null;
    return [start, end];
  }

  static Future<File> exportSessionsToXlsx(
    List<Session> sessions,
    List<Task> tasks,
  ) async {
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
    final fileName =
        'listtodo-export-${DateTime.now().toIso8601String().replaceAll(':', '-')}.xlsx';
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

  /// Parse and import: returns a map with keys:
  ///  - rows: List<Map<String,dynamic>> parsed valid rows
  ///  - errors: List<Map<String,dynamic>> parse errors with row index and reason
  static Future<Map<String, dynamic>> importSessionsFromXlsx() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (result == null || result.files.isEmpty)
      return {'rows': [], 'errors': []};

    final file = File(result.files.single.path!);
    final bytes = await file.readAsBytes();
    final excel = Excel.decodeBytes(bytes);
    final tableKey = excel.tables.keys.first;
    if (tableKey == null) return {'rows': [], 'errors': []};
    final sheet = excel.tables[tableKey]!;
    final rows = sheet.rows;

    final out = <Map<String, dynamic>>[];
    final errors = <Map<String, dynamic>>[];

    // header expected at index 0
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      // normalize length
      if (r == null || r.isEmpty) {
        errors.add({'row': i + 1, 'reason': 'empty row'});
        continue;
      }

      final rangeRaw = r.length > 0 ? r[0]?.value?.toString() ?? '' : '';
      final name = r.length > 1 ? r[1]?.value?.toString() ?? '' : '';
      final minutesCell = r.length > 2 ? r[2]?.value : null;
      final status = r.length > 3 ? r[3]?.value?.toString() ?? '' : '';

      if (rangeRaw.trim().isEmpty && name.trim().isEmpty) {
        errors.add({
          'row': i + 1,
          'reason': 'missing range and name',
          'raw': r,
        });
        continue;
      }

      // parse range: try flexible splitting by '至' or 'to'
      final parsedRange = parseRange(rangeRaw);
      if (parsedRange == null) {
        errors.add({
          'row': i + 1,
          'reason': 'time range not found or invalid',
          'raw': rangeRaw,
        });
        continue;
      }
      final start = parsedRange[0]!;
      final end = parsedRange[1]!;

      int minutes = 0;
      if (minutesCell == null || minutesCell.toString().trim().isEmpty) {
        // compute from difference and apply ceil rule
        final secs = end.difference(start).inSeconds;
        minutes = minutesFromSecondsCeil(secs);
      } else {
        minutes =
            int.tryParse(minutesCell.toString()) ??
            minutesFromSecondsCeil(end.difference(start).inSeconds);
      }

      out.add({
        'range': rangeRaw,
        'startMillis': start.millisecondsSinceEpoch,
        'endMillis': end.millisecondsSinceEpoch,
        'name': name,
        'minutes': minutes,
        'status': status,
      });
    }

    return {'rows': out, 'errors': errors};
  }

  /// Write an errors report to application documents directory and return the File.
  /// errors: List of maps with keys like 'row','reason','raw'
  static Future<File> saveErrorsReport(List<dynamic> errors) async {
    final dir = await getApplicationDocumentsDirectory();
    final fileName =
        'listtodo-import-errors-${DateTime.now().toIso8601String().replaceAll(':', '-')}.csv';
    final file = File('${dir.path}/$fileName');

    final sink = file.openWrite();
    sink.writeln('row,reason,raw');
    for (final e in errors) {
      final row = e['row']?.toString() ?? '';
      final reason = (e['reason']?.toString() ?? '').replaceAll(',', ' ');
      final raw = (e['raw']?.toString() ?? '')
          .replaceAll('\n', ' ')
          .replaceAll(',', ' ');
      sink.writeln('$row,$reason,$raw');
    }
    await sink.flush();
    await sink.close();
    return file;
  }
}
