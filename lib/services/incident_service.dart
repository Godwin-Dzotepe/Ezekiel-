import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../core/constants.dart';
import 'backend.dart';
import '../models/app_user.dart';
import '../models/incident.dart';
import '../models/misc_models.dart';
import 'audit_service.dart';
import 'notification_service.dart';
import 'session.dart';

/// Emergency SOS, incident reporting and incident management
/// (requirements 4.2.2, 4.2.3, 4.2.4 and 4.2.7).
class IncidentService {
  static FirebaseFirestore get _db => Backend.db;
  static CollectionReference<Map<String, dynamic>> get _col => _db.collection(Col.incidents);

  static Map<String, dynamic> _reporter(AppUser u) => {
        'reporterId': u.uid,
        'reporterName': u.name,
        'reporterPhone': u.phone,
        'reporterRole': u.role,
      };

  // ---------------------------------------------------------------- SOS
  static Future<String> createSos(AppUser user, LatLng where) async {
    final ref = _col.doc();
    await ref.set({
      'kind': IncidentKind.sos,
      'category': IncidentCategory.sos,
      'description': 'One-touch SOS sent by ${user.name}.',
      'mediaUrls': <String>[],
      'mediaTypes': <String>[],
      'location': GeoPoint(where.latitude, where.longitude),
      'locationNote': '',
      ..._reporter(user),
      'status': IncidentStatus.pending,
      'liveTracking': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'locationUpdatedAt': FieldValue.serverTimestamp(),
    });
    await _addUpdate(ref.id, IncidentStatus.pending, 'SOS alert raised');
    await NotificationService.toSecurity('🚨 SOS from ${user.name}', 'Emergency alert. Tap to see live location.', incidentId: ref.id);
    await AuditService.log('sos', 'SOS raised by ${user.name}');
    return ref.id;
  }

  static Future<void> updateLiveLocation(String incidentId, LatLng p) => _col.doc(incidentId).update({
        'location': GeoPoint(p.latitude, p.longitude),
        'locationUpdatedAt': FieldValue.serverTimestamp(),
      });

  static Future<void> stopTracking(String incidentId) => _col.doc(incidentId).update({'liveTracking': false});

  /// The person who raised the SOS says they are now safe.
  static Future<void> markSafe(Incident i) async {
    await _col.doc(i.id).update({
      'liveTracking': false,
      'status': IncidentStatus.resolved,
      'resolvedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _addUpdate(i.id, IncidentStatus.resolved, '${i.reporterName} marked themselves safe');
    await NotificationService.toSecurity('✅ ${i.reporterName} is safe', 'The SOS was closed by the user.', incidentId: i.id);
  }

  // ---------------------------------------------------------------- Reports
  static Future<String> createReport({
    required AppUser user,
    required String category,
    required String description,
    required List<XFile> media,
    required LatLng? location,
    required String locationNote,
  }) async {
    final ref = _col.doc();
    final urls = <String>[];
    final types = <String>[];
    for (var i = 0; i < media.length; i++) {
      final f = media[i];
      final isVideo = (f.mimeType ?? f.name).toLowerCase().contains(RegExp(r'video|\.mp4|\.mov|\.3gp|\.mkv'));
      final ext = f.name.contains('.') ? f.name.split('.').last : (isVideo ? 'mp4' : 'jpg');
      final bytes = await f.readAsBytes();
      final contentType = f.mimeType ?? (isVideo ? 'video/mp4' : 'image/jpeg');
      final storage = Backend.storage;
      if (storage == null) {
        // Demo mode: keep the picture inside the record itself (no cloud storage yet).
        urls.add(isVideo ? 'demo-video' : 'data:$contentType;base64,${base64Encode(bytes)}');
      } else {
        final sref = storage.ref('incidents/${ref.id}/${i}_${DateTime.now().millisecondsSinceEpoch}.$ext');
        await sref.putData(bytes, SettableMetadata(contentType: contentType));
        urls.add(await sref.getDownloadURL());
      }
      types.add(isVideo ? 'video' : 'image');
    }
    await ref.set({
      'kind': IncidentKind.report,
      'category': category,
      'description': description.trim(),
      'mediaUrls': urls,
      'mediaTypes': types,
      'location': location == null ? null : GeoPoint(location.latitude, location.longitude),
      'locationNote': locationNote.trim(),
      ..._reporter(user),
      'status': IncidentStatus.pending,
      'liveTracking': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _addUpdate(ref.id, IncidentStatus.pending, 'Incident reported');
    await NotificationService.toSecurity('New incident: $category', description.trim(), incidentId: ref.id);
    await AuditService.log('incident_report', '${user.name} reported "$category"');
    return ref.id;
  }

  // ---------------------------------------------------------------- Management
  static Future<void> updateStatus(Incident i, String status, String note, {Team? team}) async {
    final data = <String, dynamic>{
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (team != null) {
      data['assignedTeamId'] = team.id;
      data['assignedTeamName'] = team.name;
    }
    if (status == IncidentStatus.resolved) {
      data['resolvedAt'] = FieldValue.serverTimestamp();
      data['liveTracking'] = false;
    }
    await _col.doc(i.id).update(data);
    final text = [
      if (team != null) 'Assigned to ${team.name}',
      if (note.trim().isNotEmpty) note.trim(),
    ].join('. ');
    await _addUpdate(i.id, status, text.isEmpty ? 'Status changed' : text);
    await NotificationService.toUser(
      i.reporterId,
      'Update on your ${i.isSos ? 'SOS' : 'report'}',
      'Status: ${IncidentStatus.label(status)}${text.isEmpty ? '' : ' – $text'}',
      incidentId: i.id,
    );
    await AuditService.log('incident_update', '${i.category} from ${i.reporterName} → ${IncidentStatus.label(status)}${team != null ? ', team ${team.name}' : ''}');
  }

  static Future<void> _addUpdate(String id, String status, String note) => _col.doc(id).collection(Col.updates).add({
        'status': status,
        'note': note,
        'byId': Session.user?.uid,
        'byName': Session.user?.name ?? '',
        'at': FieldValue.serverTimestamp(),
      });

  // ---------------------------------------------------------------- Queries
  static List<Incident> _sorted(QuerySnapshot<Map<String, dynamic>> s) {
    final list = s.docs.map(Incident.fromDoc).toList();
    list.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
    return list;
  }

  static Stream<Incident?> watch(String id) => _col.doc(id).snapshots().map((d) => d.exists ? Incident.fromDoc(d) : null);

  static Stream<List<IncidentUpdate>> updates(String id) => _col
      .doc(id)
      .collection(Col.updates)
      .orderBy('at')
      .snapshots()
      .map((s) => s.docs.map(IncidentUpdate.fromDoc).toList());

  static Stream<List<Incident>> mine(String uid) =>
      _col.where('reporterId', isEqualTo: uid).limit(200).snapshots().map(_sorted);

  static Stream<List<Incident>> open() => _col
      .where('status', whereIn: [IncidentStatus.pending, IncidentStatus.assigned, IncidentStatus.inProgress])
      .snapshots()
      .map(_sorted);

  static Stream<List<Incident>> all({int limit = 1000}) =>
      _col.orderBy('createdAt', descending: true).limit(limit).snapshots().map((s) => s.docs.map(Incident.fromDoc).toList());
}
