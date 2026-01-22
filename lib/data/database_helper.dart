import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/task.dart';
import '../models/session.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('listtodo.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
    CREATE TABLE tasks (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      color INTEGER NOT NULL,
      targetDuration INTEGER NOT NULL,
      isDeleted INTEGER NOT NULL,
      createdAt INTEGER NOT NULL
    )
    ''');

    await db.execute('''
    CREATE TABLE sessions (
      id TEXT PRIMARY KEY,
      taskId TEXT NOT NULL,
      startTime INTEGER NOT NULL,
      endTime INTEGER NOT NULL,
      durationSeconds INTEGER NOT NULL,
      FOREIGN KEY (taskId) REFERENCES tasks (id)
    )
    ''');
  }

  // Task CRUD
  Future<void> insertTask(Task task) async {
    final db = await database;
    await db.insert(
      'tasks',
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Task>> getTasks() async {
    final db = await database;
    final maps = await db.query(
      'tasks',
      where: 'isDeleted = 0',
      orderBy: 'createdAt DESC',
    );
    return List.generate(maps.length, (i) => Task.fromMap(maps[i]));
  }

  Future<void> updateTask(Task task) async {
    final db = await database;
    await db.update(
      'tasks',
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  Future<void> deleteTask(String id) async {
    final db = await database;
    // Soft delete
    await db.update(
      'tasks',
      {'isDeleted': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Session CRUD
  Future<void> insertSession(Session session) async {
    final db = await database;
    await db.insert(
      'sessions',
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Session>> getSessionsForTask(String taskId) async {
    final db = await database;
    final maps = await db.query(
      'sessions',
      where: 'taskId = ?',
      whereArgs: [taskId],
      orderBy: 'startTime DESC',
    );
    return List.generate(maps.length, (i) => Session.fromMap(maps[i]));
  }

  Future<List<Session>> getSessionsForTaskAndDate(
    String taskId,
    int startTimestamp,
    int endTimestamp,
  ) async {
    final db = await database;
    final maps = await db.query(
      'sessions',
      where: 'taskId = ? AND endTime >= ? AND endTime <= ?',
      whereArgs: [taskId, startTimestamp, endTimestamp],
      orderBy: 'startTime DESC',
    );
    return List.generate(maps.length, (i) => Session.fromMap(maps[i]));
  }

  Future<List<Session>> getSessionsForDate(
    int startTimestamp,
    int endTimestamp,
  ) async {
    final db = await database;
    // Filter by endTime and ensure the task is not deleted
    final maps = await db.rawQuery(
      '''
      SELECT sessions.* 
      FROM sessions
      INNER JOIN tasks ON sessions.taskId = tasks.id
      WHERE sessions.endTime >= ? AND sessions.endTime <= ? AND tasks.isDeleted = 0
    ''',
      [startTimestamp, endTimestamp],
    );

    return List.generate(maps.length, (i) => Session.fromMap(maps[i]));
  }

  Future<void> deleteSession(String id) async {
    final db = await database;
    await db.delete('sessions', where: 'id = ?', whereArgs: [id]);
  }
}
