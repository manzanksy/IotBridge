import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../models/sensor_data.dart';

/// Database service for persisting sensor data using sqflite
class DatabaseService {
  static const String _dbName = 'iotbridge.db';
  static const int _dbVersion = 1;
  static const String _tableSensorData = 'sensor_data';

  Database? _database;

  /// Get database instance (singleton pattern)
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initialize database
  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return await openDatabase(path, version: _dbVersion, onCreate: _onCreate);
  }

  /// Create database tables
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableSensorData (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        widget_id TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        value REAL NOT NULL,
        unit TEXT
      )
    ''');

    // Create index on widget_id for faster queries
    await db.execute('''
      CREATE INDEX idx_widget_id ON $_tableSensorData (widget_id)
    ''');

    // Create index on timestamp for time-based queries
    await db.execute('''
      CREATE INDEX idx_timestamp ON $_tableSensorData (timestamp)
    ''');
  }

  // ==================== Insert Data ====================

  /// Insert sensor data
  Future<int> insertData(SensorData data) async {
    final db = await database;
    return await db.insert(
      _tableSensorData,
      data.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Insert multiple sensor data
  Future<void> insertBatch(List<SensorData> dataList) async {
    final db = await database;
    final batch = db.batch();

    for (final data in dataList) {
      batch.insert(
        _tableSensorData,
        data.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  // ==================== Query Data ====================

  /// Query sensor data by widget ID
  /// Returns latest [limit] data points
  Future<List<SensorData>> queryDataByWidget(
    String widgetId, {
    int limit = 50,
  }) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableSensorData,
      where: 'widget_id = ?',
      whereArgs: [widgetId],
      orderBy: 'timestamp DESC',
      limit: limit,
    );

    return maps.map((map) => SensorData.fromDbMap(map)).toList();
  }

  /// Query sensor data by widget ID within time range
  Future<List<SensorData>> queryDataByTimeRange(
    String widgetId,
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableSensorData,
      where: 'widget_id = ? AND timestamp >= ? AND timestamp <= ?',
      whereArgs: [
        widgetId,
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      ],
      orderBy: 'timestamp ASC',
    );

    return maps.map((map) => SensorData.fromDbMap(map)).toList();
  }

  /// Get latest sensor data for a widget
  Future<SensorData?> getLatestData(String widgetId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableSensorData,
      where: 'widget_id = ?',
      whereArgs: [widgetId],
      orderBy: 'timestamp DESC',
      limit: 1,
    );

    if (maps.isEmpty) return null;
    return SensorData.fromDbMap(maps.first);
  }

  /// Count total data points for a widget
  Future<int> countDataByWidget(String widgetId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM $_tableSensorData WHERE widget_id = ?',
      [widgetId],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==================== Delete Data ====================

  /// Delete old data for a widget (keep only latest [keepCount] records)
  Future<int> deleteOldData(String widgetId, {int keepCount = 50}) async {
    final db = await database;

    // Get the timestamp of the Nth newest record
    final List<Map<String, dynamic>> thresholdQuery = await db.query(
      _tableSensorData,
      columns: ['timestamp'],
      where: 'widget_id = ?',
      whereArgs: [widgetId],
      orderBy: 'timestamp DESC',
      limit: 1,
      offset: keepCount - 1,
    );

    if (thresholdQuery.isEmpty) {
      return 0; // Not enough data to delete
    }

    final thresholdTimestamp = thresholdQuery.first['timestamp'] as int;

    // Delete records older than threshold
    return await db.delete(
      _tableSensorData,
      where: 'widget_id = ? AND timestamp < ?',
      whereArgs: [widgetId, thresholdTimestamp],
    );
  }

  /// Delete all data for a widget
  Future<int> deleteDataByWidget(String widgetId) async {
    final db = await database;
    return await db.delete(
      _tableSensorData,
      where: 'widget_id = ?',
      whereArgs: [widgetId],
    );
  }

  /// Delete all sensor data
  Future<int> deleteAllData() async {
    final db = await database;
    return await db.delete(_tableSensorData);
  }

  // ==================== Maintenance ====================

  /// Close database connection
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }

  /// Delete database file (for testing or reset)
  Future<void> deleteDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    await databaseFactory.deleteDatabase(path);
    _database = null;
  }
}
