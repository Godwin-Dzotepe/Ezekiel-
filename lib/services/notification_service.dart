import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import 'backend.dart';
import '../models/app_user.dart';
import '../models/misc_models.dart';
import 'audit_service.dart';
import 'session.dart';

/// In-app notifications and announcements (requirement 4.2.6).
/// Documents in `notifications` are also turned into phone push
/// notifications by the optional Cloud Function in /functions.
class NotificationService {
  static FirebaseFirestore get _db => Backend.db;

  static Future<void> toUser(String uid, String title, String body, {String? incidentId}) =>
      _db.collection(Col.notifications).add({
        'title': title,
        'body': body,
        'audience': 'user',
        'targetUid': uid,
        'incidentId': incidentId,
        'isAnnouncement': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

  static Future<void> toSecurity(String title, String body, {String? incidentId}) =>
      _db.collection(Col.notifications).add({
        'title': title,
        'body': body,
        'audience': 'security',
        'incidentId': incidentId,
        'isAnnouncement': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

  static Future<void> announce(String title, String body) async {
    await _db.collection(Col.notifications).add({
      'title': title,
      'body': body,
      'audience': 'all',
      'isAnnouncement': true,
      'createdBy': Session.user?.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await AuditService.log('announcement', 'Announcement sent: $title');
  }

  /// Everything this user should see: their own notifications, announcements,
  /// and (for security staff) security alerts.
  static Stream<List<AppNotification>> forUser(AppUser user) {
    final filters = <Filter>[
      Filter('audience', isEqualTo: 'all'),
      Filter('targetUid', isEqualTo: user.uid),
      if (user.isSecurity || user.isAdmin) Filter('audience', isEqualTo: 'security'),
    ];
    final filter = filters.length == 2 ? Filter.or(filters[0], filters[1]) : Filter.or(filters[0], filters[1], filters[2]);
    return _db.collection(Col.notifications).where(filter).limit(200).snapshots().map((s) {
      final list = s.docs.map(AppNotification.fromDoc).toList();
      list.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
      return list;
    });
  }

  static Stream<List<AppNotification>> announcements() => _db
      .collection(Col.notifications)
      .where('audience', isEqualTo: 'all')
      .limit(200)
      .snapshots()
      .map((s) {
        final list = s.docs.map(AppNotification.fromDoc).toList();
        list.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
        return list;
      });
}
