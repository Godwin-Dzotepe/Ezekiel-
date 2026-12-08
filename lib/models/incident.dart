import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

class Incident {
  final String id;
  final String kind; // sos | report
  final String category;
  final String description;
  final List<String> mediaUrls;
  final List<String> mediaTypes; // image | video, same order as mediaUrls
  final LatLng? location;
  final String locationNote;
  final String reporterId;
  final String reporterName;
  final String reporterPhone;
  final String reporterRole;
  final String status;
  final String? assignedTeamId;
  final String? assignedTeamName;
  final bool liveTracking;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? resolvedAt;
  final DateTime? locationUpdatedAt;

  const Incident({
    required this.id,
    required this.kind,
    required this.category,
    required this.description,
    required this.mediaUrls,
    required this.mediaTypes,
    required this.location,
    required this.locationNote,
    required this.reporterId,
    required this.reporterName,
    required this.reporterPhone,
    required this.reporterRole,
    required this.status,
    this.assignedTeamId,
    this.assignedTeamName,
    required this.liveTracking,
    this.createdAt,
    this.updatedAt,
    this.resolvedAt,
    this.locationUpdatedAt,
  });

  bool get isSos => kind == 'sos';
  bool get isOpen => status != 'resolved';

  factory Incident.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final loc = d['location'] as GeoPoint?;
    return Incident(
      id: doc.id,
      kind: d['kind'] ?? 'report',
      category: d['category'] ?? 'Other',
      description: d['description'] ?? '',
      mediaUrls: List<String>.from(d['mediaUrls'] ?? const []),
      mediaTypes: List<String>.from(d['mediaTypes'] ?? const []),
      location: loc == null ? null : LatLng(loc.latitude, loc.longitude),
      locationNote: d['locationNote'] ?? '',
      reporterId: d['reporterId'] ?? '',
      reporterName: d['reporterName'] ?? '',
      reporterPhone: d['reporterPhone'] ?? '',
      reporterRole: d['reporterRole'] ?? '',
      status: d['status'] ?? 'pending',
      assignedTeamId: d['assignedTeamId'],
      assignedTeamName: d['assignedTeamName'],
      liveTracking: d['liveTracking'] ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
      resolvedAt: (d['resolvedAt'] as Timestamp?)?.toDate(),
      locationUpdatedAt: (d['locationUpdatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class IncidentUpdate {
  final String id;
  final String status;
  final String note;
  final String byName;
  final DateTime? at;

  const IncidentUpdate({required this.id, required this.status, required this.note, required this.byName, this.at});

  factory IncidentUpdate.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return IncidentUpdate(
      id: doc.id,
      status: d['status'] ?? '',
      note: d['note'] ?? '',
      byName: d['byName'] ?? '',
      at: (d['at'] as Timestamp?)?.toDate(),
    );
  }
}
