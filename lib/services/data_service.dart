import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import 'backend.dart';
import '../models/app_user.dart';
import '../models/misc_models.dart';
import 'audit_service.dart';

/// Emergency contacts, users, teams, ID registry and settings.
class DataService {
  static FirebaseFirestore get _db => Backend.db;

  // ------------------------------------------------ Emergency contacts (4.2.5)
  static CollectionReference<Map<String, dynamic>> _contacts(String uid) =>
      _db.collection(Col.users).doc(uid).collection(Col.contacts);

  static Stream<List<EmergencyContact>> contacts(String uid) =>
      _contacts(uid).orderBy('name').snapshots().map((s) => s.docs.map(EmergencyContact.fromDoc).toList());

  static Future<List<EmergencyContact>> contactsOnce(String uid) async =>
      (await _contacts(uid).get()).docs.map(EmergencyContact.fromDoc).toList();

  static Future<void> saveContact(String uid, {String? id, required String name, required String phone, required String relation}) {
    final data = {'name': name.trim(), 'phone': phone.trim(), 'relation': relation.trim()};
    return id == null ? _contacts(uid).add(data) : _contacts(uid).doc(id).set(data);
  }

  static Future<void> deleteContact(String uid, String id) => _contacts(uid).doc(id).delete();

  // ------------------------------------------------ Profile
  static Future<void> updateProfile(String uid, {required String name, required String phone}) =>
      _db.collection(Col.users).doc(uid).update({'name': name.trim(), 'phone': phone.trim()});

  static Future<void> saveFcmToken(String uid, String token) =>
      _db.collection(Col.users).doc(uid).update({'fcmToken': token});

  // ------------------------------------------------ User management (4.2.8)
  static Stream<List<AppUser>> users() => _db.collection(Col.users).snapshots().map((s) {
        final list = s.docs.map(AppUser.fromDoc).toList();
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return list;
      });

  static Future<void> setUserRole(AppUser u, String role) async {
    await _db.collection(Col.users).doc(u.uid).update({'role': role});
    await AuditService.log('role_change', '${u.name}: ${Roles.label(u.role)} → ${Roles.label(role)}');
  }

  static Future<void> setUserActive(AppUser u, bool active) async {
    await _db.collection(Col.users).doc(u.uid).update({'active': active});
    await AuditService.log(active ? 'user_activate' : 'user_deactivate', '${u.name} ${active ? 'activated' : 'deactivated'}');
  }

  static Future<void> setUserTeam(AppUser u, String? teamId) =>
      _db.collection(Col.users).doc(u.uid).update({'teamId': teamId});

  // ------------------------------------------------ ID registry (student ID authentication)
  static Stream<List<RegistryEntry>> registry() => _db.collection(Col.idRegistry).snapshots().map((s) {
        final list = s.docs.map(RegistryEntry.fromDoc).toList();
        list.sort((a, b) => a.idNumber.compareTo(b.idNumber));
        return list;
      });

  /// Adds many IDs at once. Each line: ID, Full name, role (student/staff).
  static Future<int> importRegistry(String text) async {
    var count = 0;
    var batch = _db.batch();
    var inBatch = 0;
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      final parts = raw.split(RegExp(r'[,;\t]')).map((p) => p.trim()).toList();
      if (parts.isEmpty || parts[0].isEmpty) continue;
      if (parts[0].toLowerCase() == 'id') continue; // header row
      final role = parts.length > 2 && parts[2].toLowerCase() == Roles.staff ? Roles.staff : Roles.student;
      batch.set(
        _db.collection(Col.idRegistry).doc(parts[0].toUpperCase()),
        {'name': parts.length > 1 ? parts[1] : '', 'role': role},
        SetOptions(merge: true),
      );
      count++;
      if (++inBatch == 400) {
        await batch.commit();
        batch = _db.batch();
        inBatch = 0;
      }
    }
    if (inBatch > 0) await batch.commit();
    await AuditService.log('registry_import', 'Imported $count ID numbers');
    return count;
  }

  static Future<void> deleteRegistry(String idNumber) async {
    await _db.collection(Col.idRegistry).doc(idNumber).delete();
    await AuditService.log('registry_delete', 'Removed ID $idNumber from registry');
  }

  // ------------------------------------------------ Teams
  static Stream<List<Team>> teams() => _db.collection(Col.teams).orderBy('name').snapshots().map((s) => s.docs.map(Team.fromDoc).toList());

  static Future<void> saveTeam({String? id, required String name, required String description}) async {
    final data = {'name': name.trim(), 'description': description.trim()};
    if (id == null) {
      await _db.collection(Col.teams).add({...data, 'memberIds': <String>[]});
    } else {
      await _db.collection(Col.teams).doc(id).update(data);
    }
    await AuditService.log('team_save', 'Saved response team "$name"');
  }

  static Future<void> deleteTeam(Team t) async {
    await _db.collection(Col.teams).doc(t.id).delete();
    await AuditService.log('team_delete', 'Deleted response team "${t.name}"');
  }

  static Future<void> setTeamMembers(Team t, List<String> ids) =>
      _db.collection(Col.teams).doc(t.id).update({'memberIds': ids});

  // ------------------------------------------------ Settings (4.2.12)
  static DocumentReference<Map<String, dynamic>> get _settings => _db.collection(Col.settings).doc('app');

  static Stream<AppSettings> settings() => _settings.snapshots().map((d) => AppSettings.fromMap(d.data()));

  static Future<AppSettings> settingsOnce() async {
    try {
      return AppSettings.fromMap((await _settings.get()).data());
    } catch (_) {
      return AppSettings.defaults;
    }
  }

  static Future<void> saveSettings(AppSettings s) async {
    await _settings.set(s.toMap());
    await AuditService.log('settings', 'System settings updated');
  }
}
