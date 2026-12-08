import 'package:cloud_firestore/cloud_firestore.dart';

class EmergencyContact {
  final String id;
  final String name;
  final String phone;
  final String relation;

  const EmergencyContact({required this.id, required this.name, required this.phone, required this.relation});

  factory EmergencyContact.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return EmergencyContact(id: doc.id, name: d['name'] ?? '', phone: d['phone'] ?? '', relation: d['relation'] ?? '');
  }
}

/// A notification. `audience` is one of: user (uses targetUid), security, all.
class AppNotification {
  final String id;
  final String title;
  final String body;
  final String audience;
  final String? targetUid;
  final String? incidentId;
  final bool isAnnouncement;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.audience,
    this.targetUid,
    this.incidentId,
    required this.isAnnouncement,
    this.createdAt,
  });

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AppNotification(
      id: doc.id,
      title: d['title'] ?? '',
      body: d['body'] ?? '',
      audience: d['audience'] ?? 'all',
      targetUid: d['targetUid'],
      incidentId: d['incidentId'],
      isAnnouncement: d['isAnnouncement'] ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class Team {
  final String id;
  final String name;
  final String description;
  final List<String> memberIds;

  const Team({required this.id, required this.name, required this.description, required this.memberIds});

  factory Team.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Team(
      id: doc.id,
      name: d['name'] ?? '',
      description: d['description'] ?? '',
      memberIds: List<String>.from(d['memberIds'] ?? const []),
    );
  }
}

class AuditLog {
  final String id;
  final String actorName;
  final String action;
  final String details;
  final DateTime? at;

  const AuditLog({required this.id, required this.actorName, required this.action, required this.details, this.at});

  factory AuditLog.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AuditLog(
      id: doc.id,
      actorName: d['actorName'] ?? '',
      action: d['action'] ?? '',
      details: d['details'] ?? '',
      at: (d['at'] as Timestamp?)?.toDate(),
    );
  }
}

class RegistryEntry {
  final String idNumber;
  final String name;
  final String role;
  final String? claimedBy;

  const RegistryEntry({required this.idNumber, required this.name, required this.role, this.claimedBy});

  factory RegistryEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return RegistryEntry(idNumber: doc.id, name: d['name'] ?? '', role: d['role'] ?? 'student', claimedBy: d['claimedBy']);
  }
}

class AppSettings {
  final String securityPhone;
  final String sosMessage;
  final int locationIntervalSeconds;

  const AppSettings({required this.securityPhone, required this.sosMessage, required this.locationIntervalSeconds});

  static const defaults = AppSettings(
    securityPhone: '+233000000000',
    sosMessage: 'EMERGENCY! I need help. My live location:',
    locationIntervalSeconds: 10,
  );

  factory AppSettings.fromMap(Map<String, dynamic>? d) {
    if (d == null) return defaults;
    return AppSettings(
      securityPhone: d['securityPhone'] ?? defaults.securityPhone,
      sosMessage: d['sosMessage'] ?? defaults.sosMessage,
      locationIntervalSeconds: (d['locationIntervalSeconds'] as num?)?.toInt() ?? defaults.locationIntervalSeconds,
    );
  }

  Map<String, dynamic> toMap() => {
        'securityPhone': securityPhone,
        'sosMessage': sosMessage,
        'locationIntervalSeconds': locationIntervalSeconds,
      };
}
