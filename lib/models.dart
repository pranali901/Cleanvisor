import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

enum UserRole { supervisor, admin }

class SessionState with ChangeNotifier {
  String username = '';
  String password = '';
  UserRole role = UserRole.supervisor;

  void setUsername(String v) { username = v; notifyListeners(); }
  void setPassword(String v) { password = v; notifyListeners(); }
  void setRole(UserRole r) { role = r; notifyListeners(); }
}

@immutable
class QrPayload {
  final int v;
  final String orgId;
  final String floorId;
  final String areaId;
  final String spotId;
  final double? lat;
  final double? lng;
  final int? lvl;
  final String label;
  final DateTime issuedAt;
  final String sig;

  const QrPayload({
    required this.v,
    required this.orgId,
    required this.floorId,
    required this.areaId,
    required this.spotId,
    required this.label,
    required this.issuedAt,
    required this.sig,
    this.lat,
    this.lng,
    this.lvl,
  });

  Map<String, dynamic> toMapUnsigned() => {
        'v': v,
        'orgId': orgId,
        'floorId': floorId,
        'areaId': areaId,
        'spotId': spotId,
        'loc': {
          if (lat != null) 'lat': lat,
          if (lng != null) 'lng': lng,
          if (lvl != null) 'lvl': lvl,
        },
        'label': label,
        'issuedAt': issuedAt.toUtc().toIso8601String(),
      };

  static String sign(Map<String, dynamic> unsigned, String secret) {
    final jsonStr = jsonEncode(unsigned);
    final h = Hmac(sha256, utf8.encode(secret));
    final digest = h.convert(utf8.encode(jsonStr));
    return base64UrlEncode(digest.bytes);
  }

  String encode() {
    final full = {
      ...toMapUnsigned(),
      'sig': sig,
    };
    return 'cv://${base64UrlEncode(utf8.encode(jsonEncode(full)))}';
  }

  static QrPayload decodeAndVerify(String data, String secret) {
    final s = data.startsWith('cv://') ? data.substring(5) : data;
    final decoded = jsonDecode(utf8.decode(base64Url.decode(s))) as Map<String, dynamic>;
    final sig = decoded['sig'] as String? ?? '';
    final copy = Map<String, dynamic>.from(decoded)..remove('sig');
    final expected = sign(copy, secret);
    if (sig != expected) {
      throw Exception('Invalid signature');
    }
    final loc = (decoded['loc'] as Map?) ?? {};
    return QrPayload(
      v: decoded['v'] as int,
      orgId: decoded['orgId'] as String,
      floorId: decoded['floorId'] as String,
      areaId: decoded['areaId'] as String,
      spotId: decoded['spotId'] as String,
      label: decoded['label'] as String,
      issuedAt: DateTime.parse(decoded['issuedAt'] as String),
      sig: sig,
      lat: (loc['lat'] as num?)?.toDouble(),
      lng: (loc['lng'] as num?)?.toDouble(),
      lvl: (loc['lvl'] as num?)?.toInt(),
    );
  }
}

@immutable
class Submission {
  final String submissionId;
  final DateTime timestamp;
  final String supervisorId;
  final String orgId;
  final String floorId;
  final String areaId;
  final String spotId;
  final String spotLabel;
  final String status; // CLEAN | ISSUE
  final int? rating;
  final String? note;

  const Submission({
    required this.submissionId,
    required this.timestamp,
    required this.supervisorId,
    required this.orgId,
    required this.floorId,
    required this.areaId,
    required this.spotId,
    required this.spotLabel,
    required this.status,
    this.rating,
    this.note,
  });

  List<String> toCsvRow() => [
        submissionId,
        timestamp.toIso8601String(),
        supervisorId,
        orgId,
        floorId,
        areaId,
        spotId,
        spotLabel,
        status,
        rating?.toString() ?? '',
        note ?? '',
      ];
}




