import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import 'backend.dart';
import '../models/misc_models.dart';
import 'session.dart';

/// Writes an audit trail of important actions (requirement 4.2.12).
class AuditService {
  static FirebaseFirestore get _db => Backend.db;

  static Future<void> log(String action, String details) async {
    final u = Session.user;
    try {
      await _db.collection(Col.auditLogs).add({
        'actorId': u?.uid,
        'actorName': u?.name ?? 'Unknown',
        'actorRole': u?.role,
        'action': action,
        'details': details,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Auditing must never block the user's action.
    }
  }

  static Stream<List<AuditLog>> recent({int limit = 300}) => _db
      .collection(Col.auditLogs)
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(AuditLog.fromDoc).toList());
}
