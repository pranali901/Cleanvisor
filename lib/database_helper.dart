import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'models.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('cleanvisor.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        email TEXT UNIQUE NOT NULL,
        phone TEXT NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // Submissions table
    await db.execute('''
      CREATE TABLE submissions (
        submission_id TEXT PRIMARY KEY,
        timestamp TEXT NOT NULL,
        supervisor_id TEXT NOT NULL,
        org_id TEXT NOT NULL,
        floor_id TEXT NOT NULL,
        area_id TEXT NOT NULL,
        spot_id TEXT NOT NULL,
        spot_label TEXT NOT NULL,
        status TEXT NOT NULL,
        rating INTEGER,
        note TEXT
      )
    ''');

    // OTP table for password reset
    await db.execute('''
      CREATE TABLE otps (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        email TEXT NOT NULL,
        otp TEXT NOT NULL,
        created_at TEXT NOT NULL,
        expires_at TEXT NOT NULL,
        used INTEGER DEFAULT 0
      )
    ''');

    // QR codes table
    await db.execute('''
      CREATE TABLE qr_codes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        qr_id TEXT UNIQUE NOT NULL,
        qr_data TEXT NOT NULL,
        org_id TEXT NOT NULL,
        floor_id TEXT NOT NULL,
        area_id TEXT NOT NULL,
        spot_id TEXT NOT NULL,
        spot_label TEXT NOT NULL,
        secret TEXT NOT NULL,
        created_at TEXT NOT NULL,
        created_by TEXT
      )
    ''');
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add QR codes table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS qr_codes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          qr_id TEXT UNIQUE NOT NULL,
          qr_data TEXT NOT NULL,
          org_id TEXT NOT NULL,
          floor_id TEXT NOT NULL,
          area_id TEXT NOT NULL,
          spot_id TEXT NOT NULL,
          spot_label TEXT NOT NULL,
          secret TEXT NOT NULL,
          created_at TEXT NOT NULL,
          created_by TEXT
        )
      ''');
    }
  }

  // User operations
  Future<int> insertUser(String email, String phone, String password, String role) async {
    final db = await database;
    return await db.insert('users', {
      'email': email,
      'phone': phone,
      'password': password,
      'role': role,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    final db = await database;
    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );
    if (result.isEmpty) return null;
    return result.first;
  }

  Future<bool> verifyUser(String email, String password) async {
    final user = await getUserByEmail(email);
    if (user == null) return false;
    return user['password'] == password;
  }

  Future<int> updatePassword(String email, String newPassword) async {
    final db = await database;
    return await db.update(
      'users',
      {'password': newPassword},
      where: 'email = ?',
      whereArgs: [email],
    );
  }

  // Submission operations
  Future<int> insertSubmission(Submission submission) async {
    final db = await database;
    return await db.insert('submissions', {
      'submission_id': submission.submissionId,
      'timestamp': submission.timestamp.toIso8601String(),
      'supervisor_id': submission.supervisorId,
      'org_id': submission.orgId,
      'floor_id': submission.floorId,
      'area_id': submission.areaId,
      'spot_id': submission.spotId,
      'spot_label': submission.spotLabel,
      'status': submission.status,
      'rating': submission.rating,
      'note': submission.note,
    });
  }

  Future<List<Submission>> getSubmissions({DateTime? startDate, DateTime? endDate}) async {
    final db = await database;
    List<Map<String, dynamic>> results;

    if (startDate != null && endDate != null) {
      results = await db.query(
        'submissions',
        where: 'timestamp >= ? AND timestamp <= ?',
        whereArgs: [
          startDate.toUtc().toIso8601String(),
          endDate.toUtc().toIso8601String(),
        ],
        orderBy: 'timestamp DESC',
      );
    } else {
      results = await db.query(
        'submissions',
        orderBy: 'timestamp DESC',
      );
    }

    return results.map((map) => Submission(
      submissionId: map['submission_id'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      supervisorId: map['supervisor_id'] as String,
      orgId: map['org_id'] as String,
      floorId: map['floor_id'] as String,
      areaId: map['area_id'] as String,
      spotId: map['spot_id'] as String,
      spotLabel: map['spot_label'] as String,
      status: map['status'] as String,
      rating: map['rating'] as int?,
      note: map['note'] as String?,
    )).toList();
  }

  Future<List<Submission>> getMonthlySubmissions(int year, int month) async {
    final startDate = DateTime(year, month, 1);
    final endDate = DateTime(year, month + 1, 0, 23, 59, 59);
    return await getSubmissions(startDate: startDate, endDate: endDate);
  }

  // OTP operations
  Future<int> insertOTP(String email, String otp) async {
    final db = await database;
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(minutes: 10));
    
    return await db.insert('otps', {
      'email': email,
      'otp': otp,
      'created_at': now.toIso8601String(),
      'expires_at': expiresAt.toIso8601String(),
      'used': 0,
    });
  }

  Future<bool> verifyOTP(String email, String otp) async {
    final db = await database;
    final result = await db.query(
      'otps',
      where: 'email = ? AND otp = ? AND used = 0 AND expires_at > ?',
      whereArgs: [email, otp, DateTime.now().toIso8601String()],
      limit: 1,
    );

    if (result.isEmpty) return false;

    // Mark OTP as used
    await db.update(
      'otps',
      {'used': 1},
      where: 'email = ? AND otp = ?',
      whereArgs: [email, otp],
    );

    return true;
  }

  // QR Code operations
  Future<int> insertQRCode({
    required String qrId,
    required String qrData,
    required String orgId,
    required String floorId,
    required String areaId,
    required String spotId,
    required String spotLabel,
    required String secret,
    String? createdBy,
  }) async {
    final db = await database;
    return await db.insert('qr_codes', {
      'qr_id': qrId,
      'qr_data': qrData,
      'org_id': orgId,
      'floor_id': floorId,
      'area_id': areaId,
      'spot_id': spotId,
      'spot_label': spotLabel,
      'secret': secret,
      'created_at': DateTime.now().toIso8601String(),
      'created_by': createdBy,
    });
  }

  Future<List<Map<String, dynamic>>> getQRCodes() async {
    final db = await database;
    return await db.query(
      'qr_codes',
      orderBy: 'created_at DESC',
    );
  }

  Future<Map<String, dynamic>?> getQRCodeBySpotId(String spotId) async {
    final db = await database;
    final result = await db.query(
      'qr_codes',
      where: 'spot_id = ?',
      whereArgs: [spotId],
      orderBy: 'created_at DESC',
      limit: 1,
    );
    if (result.isEmpty) return null;
    return result.first;
  }

  Future<Map<String, dynamic>?> getQRCodeByData(String qrData) async {
    final db = await database;
    final result = await db.query(
      'qr_codes',
      where: 'qr_data = ?',
      whereArgs: [qrData],
      limit: 1,
    );
    if (result.isEmpty) return null;
    return result.first;
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}

