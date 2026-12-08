import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';

class DemoAccount {
  final String uid;
  final String email;
  final String password;
  final String label;
  const DemoAccount(this.uid, this.email, this.password, this.label);
}

/// Sample data used in demo mode (before Firebase is connected).
/// All people and events here are fictional.
class DemoData {
  DemoData._();

  static const password = 'demo1234';

  /// Accounts that can log in while in demo mode.
  static const accounts = [
    DemoAccount('demo-admin', 'admin@vvu.demo', password, 'Administrator'),
    DemoAccount('demo-officer', 'officer@vvu.demo', password, 'Security officer'),
    DemoAccount('demo-student', 'student@vvu.demo', password, 'Student'),
  ];

  static Future<void> seed(FirebaseFirestore db) async {
    final rnd = Random(7);
    final now = DateTime.now();
    Timestamp ago(Duration d) => Timestamp.fromDate(now.subtract(d));

    // ------------------------------------------------------------ teams
    const teams = {
      'team-gate': ('Main Gate Patrol', 'Main entrance, car park and visitor access'),
      'team-hostel': ('Hostels Patrol', 'Male and female hostels, night patrol'),
      'team-medical': ('Medical Response', 'First aid and transport to the clinic'),
    };

    // ------------------------------------------------------------ users
    final users = <String, Map<String, dynamic>>{
      'demo-admin': {'name': 'Grace Asamoah', 'email': 'admin@vvu.demo', 'phone': '0244000001', 'idNumber': '', 'role': Roles.admin},
      'demo-officer': {'name': 'Kwame Asante', 'email': 'officer@vvu.demo', 'phone': '0244000002', 'idNumber': 'SEC001', 'role': Roles.security, 'teamId': 'team-gate'},
      'demo-officer2': {'name': 'Ama Owusu', 'email': 'officer2@vvu.demo', 'phone': '0244000003', 'idNumber': 'SEC002', 'role': Roles.security, 'teamId': 'team-hostel'},
      'demo-officer3': {'name': 'Yaw Boakye', 'email': 'officer3@vvu.demo', 'phone': '0244000004', 'idNumber': 'SEC003', 'role': Roles.security, 'teamId': 'team-medical'},
      'demo-student': {'name': 'Kofi Mensah', 'email': 'student@vvu.demo', 'phone': '0244000010', 'idNumber': '223IT0100001', 'role': Roles.student},
      'demo-s2': {'name': 'Akosua Boateng', 'email': 'akosua@vvu.demo', 'phone': '0244000011', 'idNumber': '223BA0100002', 'role': Roles.student},
      'demo-s3': {'name': 'Yaw Darko', 'email': 'yaw@vvu.demo', 'phone': '0244000012', 'idNumber': '223NU0100003', 'role': Roles.student},
      'demo-s4': {'name': 'Efua Addo', 'email': 'efua@vvu.demo', 'phone': '0244000013', 'idNumber': '223IT0100004', 'role': Roles.student},
      'demo-s5': {'name': 'Kojo Appiah', 'email': 'kojo@vvu.demo', 'phone': '0244000014', 'idNumber': '223CS0100005', 'role': Roles.student},
      'demo-s6': {'name': 'Abena Ofori', 'email': 'abena@vvu.demo', 'phone': '0244000015', 'idNumber': '223TH0100006', 'role': Roles.student},
      'demo-staff': {'name': 'Daniel Tetteh', 'email': 'daniel@vvu.demo', 'phone': '0244000016', 'idNumber': 'STF0042', 'role': Roles.staff},
      'demo-visitor': {'name': 'Esi Quaye (Visitor)', 'email': 'esi@vvu.demo', 'phone': '0244000017', 'idNumber': 'VIS001', 'role': Roles.visitor, 'active': false},
    };
    for (final e in users.entries) {
      await db.collection(Col.users).doc(e.key).set({
        'active': true,
        'teamId': null,
        ...e.value,
        'createdAt': ago(Duration(days: 70 - rnd.nextInt(10))),
      });
    }
    for (final t in teams.entries) {
      await db.collection(Col.teams).doc(t.key).set({
        'name': t.value.$1,
        'description': t.value.$2,
        'memberIds': [for (final u in users.entries) if (u.value['teamId'] == t.key) u.key],
      });
    }

    // Emergency contacts for the demo student.
    final contacts = db.collection(Col.users).doc('demo-student').collection(Col.contacts);
    await contacts.add({'name': 'Mrs. Mensah', 'phone': '0200000001', 'relation': 'Mother'});
    await contacts.add({'name': 'Kwesi (room-mate)', 'phone': '0200000002', 'relation': 'Friend'});

    // ------------------------------------------------------------ ID registry
    for (final u in users.entries) {
      final role = u.value['role'];
      if (role == Roles.student || role == Roles.staff) {
        await db.collection(Col.idRegistry).doc(u.value['idNumber']).set({'name': u.value['name'], 'role': role, 'claimedBy': u.key});
      }
    }
    const unclaimed = [
      ('223IT0100946', 'Ezekiel Agoe Kumah', Roles.student),
      ('223IT0100010', 'Selorm Agbeko', Roles.student),
      ('223NU0100011', 'Adwoa Sarpong', Roles.student),
      ('STF0050', 'Peter Ankrah', Roles.staff),
    ];
    for (final r in unclaimed) {
      await db.collection(Col.idRegistry).doc(r.$1).set({'name': r.$2, 'role': r.$3});
    }

    // ------------------------------------------------------------ incidents
    // Places on campus (offsets from the campus centre). The first three are hotspots.
    const places = [
      (0.0014, -0.0010, 'Behind the library', 9),
      (-0.0011, 0.0012, 'Male hostel area', 8),
      (0.0004, 0.0019, 'Main gate', 6),
      (-0.0006, -0.0015, 'Science block', 2),
      (0.0020, 0.0006, 'Sports field', 2),
      (-0.0018, -0.0004, 'Female hostel', 3),
      (0.0001, -0.0002, 'Administration block', 1),
      (-0.0002, 0.0005, 'Cafeteria', 2),
    ];
    final weighted = [for (final p in places) for (var k = 0; k < p.$4; k++) p];
    const catsByWeight = [
      'Theft', 'Theft', 'Theft', 'Theft', 'Harassment', 'Harassment', 'Suspicious activity', 'Suspicious activity',
      'Medical emergency', 'Medical emergency', 'Accident', 'Assault', 'Unauthorized entry', 'Fire outbreak', 'Other',
    ];
    const descriptions = {
      'Theft': 'My laptop bag was taken while I left it on a table for a few minutes.',
      'Harassment': 'A group of young men kept following and shouting at students walking past.',
      'Suspicious activity': 'Two people without ID cards were checking door handles of the rooms.',
      'Medical emergency': 'A student collapsed and is breathing but not responding well.',
      'Accident': 'A motorbike hit a student crossing the road; minor injuries to the leg.',
      'Assault': 'Two students were fighting and one is bleeding from the nose.',
      'Unauthorized entry': 'Someone climbed over the fence near the back gate.',
      'Fire outbreak': 'Smoke coming from an electrical socket in the corridor.',
      'Other': 'Street light has been off for three days, the path is very dark at night.',
    };
    final reporters = ['demo-s2', 'demo-s3', 'demo-s4', 'demo-s5', 'demo-s6', 'demo-staff', 'demo-student'];
    final teamIds = teams.keys.toList();

    Future<void> addIncident({
      required String reporter,
      required String kind,
      required String category,
      required String description,
      required (double, double, String, int) place,
      required Duration age,
      required String status,
      bool live = false,
      String? team,
      List<String> media = const [],
    }) async {
      final u = users[reporter]!;
      final created = now.subtract(age);
      final jitter = 0.00012;
      final ref = db.collection(Col.incidents).doc();
      final resolved = status == IncidentStatus.resolved ? created.add(Duration(minutes: 12 + rnd.nextInt(170))) : null;
      await ref.set({
        'kind': kind,
        'category': category,
        'description': description,
        'mediaUrls': media,
        'mediaTypes': [for (final _ in media) 'image'],
        'location': GeoPoint(
          kCampusCenter.latitude + place.$1 + (rnd.nextDouble() - 0.5) * jitter,
          kCampusCenter.longitude + place.$2 + (rnd.nextDouble() - 0.5) * jitter,
        ),
        'locationNote': kind == IncidentKind.sos ? '' : place.$3,
        'reporterId': reporter,
        'reporterName': u['name'],
        'reporterPhone': u['phone'],
        'reporterRole': u['role'],
        'status': status,
        'assignedTeamId': team,
        'assignedTeamName': team == null ? null : teams[team]!.$1,
        'liveTracking': live,
        'createdAt': Timestamp.fromDate(created),
        'updatedAt': Timestamp.fromDate(resolved ?? created.add(const Duration(minutes: 5))),
        'resolvedAt': resolved == null ? null : Timestamp.fromDate(resolved),
        'locationUpdatedAt': live ? ago(const Duration(seconds: 20)) : null,
      });
      final upd = ref.collection(Col.updates);
      await upd.add({'status': IncidentStatus.pending, 'note': kind == IncidentKind.sos ? 'SOS alert raised' : 'Incident reported', 'byName': u['name'], 'at': Timestamp.fromDate(created)});
      if (team != null) {
        await upd.add({
          'status': IncidentStatus.assigned,
          'note': 'Assigned to ${teams[team]!.$1}',
          'byName': 'Kwame Asante',
          'at': Timestamp.fromDate(created.add(const Duration(minutes: 3))),
        });
      }
      if (status == IncidentStatus.inProgress || status == IncidentStatus.resolved) {
        await upd.add({
          'status': IncidentStatus.inProgress,
          'note': 'Officers on the way to the location',
          'byName': 'Kwame Asante',
          'at': Timestamp.fromDate(created.add(const Duration(minutes: 6))),
        });
      }
      if (resolved != null) {
        await upd.add({'status': IncidentStatus.resolved, 'note': 'Situation handled and recorded', 'byName': 'Ama Owusu', 'at': Timestamp.fromDate(resolved)});
      }
      if (status != IncidentStatus.resolved) {
        await db.collection(Col.notifications).add({
          'title': kind == IncidentKind.sos ? '🚨 SOS from ${u['name']}' : 'New incident: $category',
          'body': description,
          'audience': 'security',
          'incidentId': ref.id,
          'isAnnouncement': false,
          'createdAt': Timestamp.fromDate(created),
        });
      }
      if (reporter == 'demo-student' && team != null) {
        await db.collection(Col.notifications).add({
          'title': 'Update on your ${kind == IncidentKind.sos ? 'SOS' : 'report'}',
          'body': 'Status: ${IncidentStatus.label(status)} – Assigned to ${teams[team]!.$1}',
          'audience': 'user',
          'targetUid': reporter,
          'incidentId': ref.id,
          'isAnnouncement': false,
          'createdAt': Timestamp.fromDate(created.add(const Duration(minutes: 3))),
        });
      }
    }

    // History: ~70 incidents spread over the last 90 days.
    for (var k = 0; k < 70; k++) {
      final cat = catsByWeight[rnd.nextInt(catsByWeight.length)];
      final isSos = rnd.nextInt(6) == 0;
      final age = Duration(days: 2 + rnd.nextInt(88), hours: rnd.nextInt(24), minutes: rnd.nextInt(60));
      await addIncident(
        reporter: reporters[rnd.nextInt(reporters.length)],
        kind: isSos ? IncidentKind.sos : IncidentKind.report,
        category: isSos ? IncidentCategory.sos : cat,
        description: isSos ? 'One-touch SOS sent.' : descriptions[cat]!,
        place: weighted[rnd.nextInt(weighted.length)],
        age: age,
        // Old cases are closed; only a few from the last week are still being handled.
        status: !isSos && age.inDays < 7 && rnd.nextInt(3) == 0 ? IncidentStatus.inProgress : IncidentStatus.resolved,
        team: teamIds[rnd.nextInt(teamIds.length)],
      );
    }

    // Live situation right now.
    await addIncident(
      reporter: 'demo-s2',
      kind: IncidentKind.sos,
      category: IncidentCategory.sos,
      description: 'One-touch SOS sent by Akosua Boateng.',
      place: places[0],
      age: const Duration(minutes: 3),
      status: IncidentStatus.pending,
      live: true,
    );
    await addIncident(
      reporter: 'demo-s5',
      kind: IncidentKind.report,
      category: 'Medical emergency',
      description: descriptions['Medical emergency']!,
      place: places[7],
      age: const Duration(minutes: 18),
      status: IncidentStatus.inProgress,
      team: 'team-medical',
    );
    await addIncident(
      reporter: 'demo-s3',
      kind: IncidentKind.report,
      category: 'Suspicious activity',
      description: descriptions['Suspicious activity']!,
      place: places[1],
      age: const Duration(minutes: 47),
      status: IncidentStatus.assigned,
      team: 'team-hostel',
    );
    await addIncident(
      reporter: 'demo-staff',
      kind: IncidentKind.report,
      category: 'Theft',
      description: 'Projector missing from lecture room 4 after the evening class.',
      place: places[3],
      age: const Duration(hours: 2, minutes: 10),
      status: IncidentStatus.pending,
    );
    // The demo student's own reports.
    await addIncident(
      reporter: 'demo-student',
      kind: IncidentKind.report,
      category: 'Theft',
      description: 'My phone was stolen from my bag in the library.',
      place: places[0],
      age: const Duration(days: 1, hours: 3),
      status: IncidentStatus.inProgress,
      team: 'team-gate',
    );

    // ------------------------------------------------------------ announcements
    await db.collection(Col.notifications).add({
      'title': 'Fire drill on Friday at 10 am',
      'body': 'All students and staff should gather at the sports field when the alarm sounds.',
      'audience': 'all',
      'isAnnouncement': true,
      'createdBy': 'Grace Asamoah',
      'createdAt': ago(const Duration(days: 1, hours: 5)),
    });
    await db.collection(Col.notifications).add({
      'title': 'Avoid the path behind the library at night',
      'body': 'Several thefts were reported there this month. Walk in groups and use the main road after 8 pm.',
      'audience': 'all',
      'isAnnouncement': true,
      'createdBy': 'Grace Asamoah',
      'createdAt': ago(const Duration(days: 4)),
    });

    // ------------------------------------------------------------ settings & audit
    await db.collection(Col.settings).doc('app').set({
      'securityPhone': '+233302000000',
      'sosMessage': 'EMERGENCY! I need help. My live location:',
      'locationIntervalSeconds': 10,
    });
    const logs = [
      ('Grace Asamoah', 'login', 'Grace Asamoah signed in', 30),
      ('Grace Asamoah', 'registry_import', 'Imported 11 ID numbers', 29),
      ('Grace Asamoah', 'user_create', 'Created Security Officer account for Kwame Asante (officer@vvu.demo)', 28),
      ('Grace Asamoah', 'team_save', 'Saved response team "Main Gate Patrol"', 28),
      ('Kwame Asante', 'incident_update', 'Theft → Resolved, team Main Gate Patrol', 10),
      ('Grace Asamoah', 'announcement', 'Announcement sent: Avoid the path behind the library at night', 4),
      ('Grace Asamoah', 'user_deactivate', 'Esi Quaye (Visitor) deactivated', 2),
      ('Grace Asamoah', 'announcement', 'Announcement sent: Fire drill on Friday at 10 am', 1),
    ];
    for (final l in logs) {
      await db.collection(Col.auditLogs).add({
        'actorName': l.$1,
        'action': l.$2,
        'details': l.$3,
        'at': ago(Duration(days: l.$4, minutes: rnd.nextInt(600))),
      });
    }
  }
}
