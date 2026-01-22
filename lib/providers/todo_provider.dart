import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/task.dart';
import '../models/session.dart';
import '../data/database_helper.dart';

class TodoProvider with ChangeNotifier {
  List<Task> _tasks = [];
  List<Task> get tasks => _tasks;

  // Timer State
  String? _activeTaskId;
  Timer? _timer;
  int _currentSeconds = 0;
  bool _isPaused = false;

  // Robust timer state
  DateTime? _sessionStartTime; // When the session originally started
  Duration _accumulatedDuration =
      Duration.zero; // Time accrued before current segment
  DateTime? _currentSegmentStartTime; // Start of current running segment

  // Cache for today's durations per task
  Map<String, int> _todayTaskDurations = {};

  // Stats Screen Data
  Map<String, int> _statsDurations = {};
  int _statsTotalDuration = 0;

  DateTime _currentStatsDate = DateTime.now();

  String? get activeTaskId => _activeTaskId;
  int get currentSeconds => _currentSeconds;
  bool get isPaused => _isPaused;
  DateTime get currentStatsDate => _currentStatsDate;

  Map<String, int> get statsDurations => _statsDurations;
  int get statsTotalDuration => _statsTotalDuration;

  TodoProvider() {
    _loadTasks();
    loadStatsForDate(DateTime.now());
    _restoreTimerState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    _tasks = await DatabaseHelper.instance.getTasks();
    notifyListeners();
  }

  Future<void> addTask(String name, {int? color, int? targetDuration}) async {
    final newTask = Task(
      id: const Uuid().v4(),
      name: name,
      color: color ?? 0xFF2196F3,
      targetDuration: targetDuration ?? 0,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    await DatabaseHelper.instance.insertTask(newTask);
    await _loadTasks();
  }

  Future<void> updateTask(Task task) async {
    await DatabaseHelper.instance.updateTask(task);
    await _loadTasks();
  }

  Future<void> deleteTask(String id) async {
    await DatabaseHelper.instance.deleteTask(id);
    await _loadTasks();
  }

  // Timer Logic
  Future<void> _saveTimerState() async {
    final prefs = await SharedPreferences.getInstance();
    if (_activeTaskId == null) {
      await prefs.remove('activeTaskId');
      await prefs.remove('isPaused');
      await prefs.remove('sessionStartTime');
      await prefs.remove('accumulatedSeconds');
      await prefs.remove('segmentStartTime');
      return;
    }

    await prefs.setString('activeTaskId', _activeTaskId!);
    await prefs.setBool('isPaused', _isPaused);
    await prefs.setInt(
      'sessionStartTime',
      _sessionStartTime?.millisecondsSinceEpoch ?? 0,
    );
    await prefs.setInt('accumulatedSeconds', _accumulatedDuration.inSeconds);
    await prefs.setInt(
      'segmentStartTime',
      _currentSegmentStartTime?.millisecondsSinceEpoch ?? 0,
    );
  }

  Future<void> _restoreTimerState() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTaskId = prefs.getString('activeTaskId');
    if (savedTaskId == null) return;

    final savedIsPaused = prefs.getBool('isPaused') ?? false;
    final savedSessionStart = prefs.getInt('sessionStartTime') ?? 0;
    final savedAccumulated = prefs.getInt('accumulatedSeconds') ?? 0;
    final savedSegmentStart = prefs.getInt('segmentStartTime') ?? 0;

    _activeTaskId = savedTaskId;
    _isPaused = savedIsPaused;
    _sessionStartTime = savedSessionStart > 0
        ? DateTime.fromMillisecondsSinceEpoch(savedSessionStart)
        : null;
    _accumulatedDuration = Duration(seconds: savedAccumulated);
    _currentSegmentStartTime = (!savedIsPaused && savedSegmentStart > 0)
        ? DateTime.fromMillisecondsSinceEpoch(savedSegmentStart)
        : null;

    if (!_isPaused && _currentSegmentStartTime != null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        _updateTimerDisplay();
      });
    } else {
      _updateTimerDisplay();
    }
  }

  void _startTimerTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _updateTimerDisplay();
    });
  }

  void _updateTimerDisplay() {
    if (_isPaused) {
      _currentSeconds = _accumulatedDuration.inSeconds;
    } else if (_currentSegmentStartTime != null) {
      final now = DateTime.now();
      final segment = now.difference(_currentSegmentStartTime!);
      _currentSeconds = (_accumulatedDuration + segment).inSeconds;
    }
    notifyListeners();
  }

  void startTimer(String taskId) {
    if (_activeTaskId != null) return; // Only one task at a time

    _activeTaskId = taskId;
    _currentSeconds = 0;
    _isPaused = false;
    _sessionStartTime = DateTime.now();
    _currentSegmentStartTime = DateTime.now();
    _accumulatedDuration = Duration.zero;

    _startTimerTicker();
    _saveTimerState();
    notifyListeners();
  }

  void pauseTimer() {
    if (_isPaused || _currentSegmentStartTime == null) return;

    _accumulatedDuration += DateTime.now().difference(
      _currentSegmentStartTime!,
    );
    _currentSegmentStartTime = null;
    _isPaused = true;
    _timer?.cancel();
    _updateTimerDisplay();
    _saveTimerState();
  }

  void resumeTimer() {
    if (!_isPaused) return;

    _currentSegmentStartTime = DateTime.now();
    _isPaused = false;
    _startTimerTicker();
    _updateTimerDisplay();
    _saveTimerState();
  }

  Future<bool> stopTimer() async {
    if (_activeTaskId == null || _sessionStartTime == null) return false;

    // Calculate final duration
    if (!_isPaused && _currentSegmentStartTime != null) {
      _accumulatedDuration += DateTime.now().difference(
        _currentSegmentStartTime!,
      );
    }

    // Capture values before reset
    final finalDuration = _accumulatedDuration.inSeconds;
    final finalTaskId = _activeTaskId!;
    final finalStartTime = _sessionStartTime!.millisecondsSinceEpoch;
    final finalEndTime = DateTime.now().millisecondsSinceEpoch;

    _timer?.cancel();
    _timer = null;

    // Reset state
    _activeTaskId = null;
    _currentSeconds = 0;
    _isPaused = false;
    _sessionStartTime = null;
    _currentSegmentStartTime = null;
    _accumulatedDuration = Duration.zero;

    final session = Session(
      id: const Uuid().v4(),
      taskId: finalTaskId,
      startTime: finalStartTime,
      endTime: finalEndTime,
      durationSeconds: finalDuration,
    );

    if (finalDuration < 1) {
      await _saveTimerState();
      return false;
    }

    await DatabaseHelper.instance.insertSession(session);

    // Refresh stats
    await loadStatsForDate(_currentStatsDate);
    await _saveTimerState();
    return true;
  }

  // Statistics & Today's Info
  Future<void> loadStatsRange(DateTime start, DateTime end) async {
    final startMillis = start.millisecondsSinceEpoch;
    final endMillis = end.millisecondsSinceEpoch;

    final sessions = await DatabaseHelper.instance.getSessionsForDate(
      startMillis,
      endMillis,
    );

    _statsDurations = {};
    _statsTotalDuration = 0;
    for (var session in sessions) {
      _statsDurations[session.taskId] =
          (_statsDurations[session.taskId] ?? 0) + session.durationSeconds;
      _statsTotalDuration += session.durationSeconds;
    }
    notifyListeners();
  }

  Future<void> loadStatsForDate(DateTime date) async {
    _currentStatsDate = DateTime(date.year, date.month, date.day);
    final startOfDay = DateTime(
      date.year,
      date.month,
      date.day,
    ).millisecondsSinceEpoch;
    final endOfDay = DateTime(
      date.year,
      date.month,
      date.day,
      23,
      59,
      59,
    ).millisecondsSinceEpoch;

    final sessions = await DatabaseHelper.instance.getSessionsForDate(
      startOfDay,
      endOfDay,
    );

    _todayTaskDurations = {};
    for (var session in sessions) {
      _todayTaskDurations[session.taskId] =
          (_todayTaskDurations[session.taskId] ?? 0) + session.durationSeconds;
    }
    notifyListeners();
  }

  Future<List<Session>> getSessionsForTaskOnDate(
    String taskId,
    DateTime date,
  ) async {
    final startOfDay = DateTime(
      date.year,
      date.month,
      date.day,
    ).millisecondsSinceEpoch;
    final endOfDay = DateTime(
      date.year,
      date.month,
      date.day,
      23,
      59,
      59,
    ).millisecondsSinceEpoch;
    return DatabaseHelper.instance.getSessionsForTaskAndDate(
      taskId,
      startOfDay,
      endOfDay,
    );
  }

  Future<List<Session>> getSessionsForDate(DateTime date) async {
    final startOfDay = DateTime(
      date.year,
      date.month,
      date.day,
    ).millisecondsSinceEpoch;
    final endOfDay = DateTime(
      date.year,
      date.month,
      date.day,
      23,
      59,
      59,
    ).millisecondsSinceEpoch;
    return DatabaseHelper.instance.getSessionsForDate(startOfDay, endOfDay);
  }

  Future<List<Session>> getSessionsInRange(DateTime start, DateTime end) async {
    final startMillis = DateTime(
      start.year,
      start.month,
      start.day,
    ).millisecondsSinceEpoch;
    final endMillis = DateTime(
      end.year,
      end.month,
      end.day,
      23,
      59,
      59,
    ).millisecondsSinceEpoch;
    return DatabaseHelper.instance.getSessionsForDate(startMillis, endMillis);
  }

  Future<void> deleteSession(String sessionId) async {
    await DatabaseHelper.instance.deleteSession(sessionId);
    await loadStatsForDate(_currentStatsDate);
  }

  /// Import parsed session rows into database
  /// rows: list of maps with keys: startMillis, endMillis, name, minutes, status, range
  /// options:
  ///  - createMissingTask: if true, create a new Task when name not found
  ///  - skipDuplicate: if true, skip inserting sessions that match existing start&end for same task
  Future<Map<String, int>> importSessions(
    List<Map<String, dynamic>> rows, {
    required bool createMissingTask,
    required bool skipDuplicate,
  }) async {
    int imported = 0;
    int skippedMissingTask = 0;
    int skippedDuplicate = 0;
    int createdTasks = 0;

    // Load current tasks
    await _loadTasks();
    final nameToTask = {for (var t in _tasks) t.name.toLowerCase(): t};

    for (final row in rows) {
      final name = (row['name'] ?? '').toString();
      if (name.isEmpty) {
        skippedMissingTask++;
        continue;
      }

      Task? task = nameToTask[name.toLowerCase()];
      if (task == null) {
        if (createMissingTask) {
          final newTask = Task(
            id: const Uuid().v4(),
            name: name,
            createdAt: DateTime.now().millisecondsSinceEpoch,
          );
          await DatabaseHelper.instance.insertTask(newTask);
          createdTasks++;
          // reload tasks map
          await _loadTasks();
          task = _tasks.firstWhere((t) => t.id == newTask.id);
          nameToTask[task.name.toLowerCase()] = task;
        } else {
          skippedMissingTask++;
          continue;
        }
      }

      final start = row['startMillis'] as int;
      final end = row['endMillis'] as int;

      // Overlap detection: if there's any existing session for the same task that overlaps
      // with the imported session, merge by extending the start/end to encompass both.
      // Default behavior: MERGE overlaps.
      final overlapping = await DatabaseHelper.instance.database.then((
        db,
      ) async {
        final maps = await db.query(
          'sessions',
          where: 'taskId = ? AND NOT (endTime <= ? OR startTime >= ?)',
          whereArgs: [task!.id, start, end],
        );
        return maps;
      });

      if (overlapping.isNotEmpty) {
        // Merge: compute combined start/end and duration
        final existing = overlapping.first; // merge with first found
        final existingStart = existing['startTime'] as int;
        final existingEnd = existing['endTime'] as int;
        final mergedStart = start < existingStart ? start : existingStart;
        final mergedEnd = end > existingEnd ? end : existingEnd;
        final mergedDurationSeconds = (mergedEnd - mergedStart) ~/ 1000;

        // Update existing session record
        await DatabaseHelper.instance.database.then((db) async {
          await db.update(
            'sessions',
            {
              'startTime': mergedStart,
              'endTime': mergedEnd,
              'durationSeconds': mergedDurationSeconds,
            },
            where: 'id = ?',
            whereArgs: [existing['id']],
          );
        });

        // count as imported (merged)
        imported++;
        continue;
      }

      // Check duplicate: exact same start & end & taskId
      final existing = await DatabaseHelper.instance.database.then((db) async {
        final maps = await db.query(
          'sessions',
          where: 'taskId = ? AND startTime = ? AND endTime = ?',
          whereArgs: [task!.id, start, end],
        );
        return maps;
      });

      if (existing.isNotEmpty && skipDuplicate) {
        skippedDuplicate++;
        continue;
      }

      final durationSeconds = ((row['minutes'] as int) * 60);
      final session = Session(
        id: const Uuid().v4(),
        taskId: task.id,
        startTime: start,
        endTime: end,
        durationSeconds: durationSeconds,
      );

      await DatabaseHelper.instance.insertSession(session);
      imported++;
    }

    // Refresh stats and tasks
    await _loadTasks();
    await loadStatsForDate(_currentStatsDate);

    return {
      'imported': imported,
      'skippedMissingTask': skippedMissingTask,
      'skippedDuplicate': skippedDuplicate,
      'createdTasks': createdTasks,
    };
  }

  int getTodayDuration(String taskId) {
    return _todayTaskDurations[taskId] ?? 0;
  }

  // Get total today duration
  int get totalTodayDuration {
    return _todayTaskDurations.values.fold(0, (sum, val) => sum + val);
  }

  int get todayTaskCount {
    return _todayTaskDurations.keys.length;
  }

  Task? get topTaskToday {
    if (_todayTaskDurations.isEmpty) return null;
    String topId = _todayTaskDurations.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
    if (_tasks.isEmpty) return null;
    return _tasks.firstWhere((t) => t.id == topId, orElse: () => _tasks.first);
  }

  // Get sessions for chart (Task Name -> Duration)
  Map<String, double> getChartData() {
    Map<String, double> data = {};
    for (var task in _tasks) {
      if (_todayTaskDurations.containsKey(task.id)) {
        data[task.name] = _todayTaskDurations[task.id]!.toDouble();
      }
    }
    return data;
  }
}
