import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vvu_campus_safety/admin/admin_shell.dart';
import 'package:vvu_campus_safety/auth/auth_gate.dart';
import 'package:vvu_campus_safety/core/constants.dart';
import 'package:vvu_campus_safety/core/theme.dart';
import 'package:vvu_campus_safety/models/misc_models.dart';
import 'package:vvu_campus_safety/services/auth_service.dart';
import 'package:vvu_campus_safety/services/backend.dart';
import 'package:vvu_campus_safety/services/data_service.dart';
import 'package:vvu_campus_safety/services/incident_service.dart';
import 'package:vvu_campus_safety/services/notification_service.dart';
import 'package:vvu_campus_safety/services/session.dart';
import 'package:vvu_campus_safety/widgets/incident_detail.dart';

Future<void> pumpFor(WidgetTester t, [int ms = 600]) async {
  for (var k = 0; k < ms ~/ 100; k++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

void main() {
  setUp(() async {
    await Backend.init(forceDemo: true);
    if (Session.user != null) await AuthService.logout();
  });

  group('Authentication (4.2.1)', () {
    test('demo starts in demo mode with sample data', () async {
      expect(Backend.demo, isTrue);
      final incidents = await Backend.db.collection(Col.incidents).get();
      expect(incidents.docs.length, greaterThan(40));
    });

    test('login works with right password, fails with wrong one', () async {
      final u = await AuthService.login('admin@vvu.demo', 'demo1234');
      expect(u.role, Roles.admin);
      await AuthService.logout();
      expect(() => AuthService.login('admin@vvu.demo', 'wrong'), throwsA(isA<AuthException>()));
    });

    test('deactivated account cannot log in', () async {
      await AuthService.login('admin@vvu.demo', 'demo1234');
      await AuthService.adminCreateUser(name: 'Test Visitor', email: 'tv@vvu.demo', phone: '0200000000', password: 'password1', role: Roles.visitor);
      final users = await DataService.users().first;
      final tv = users.firstWhere((u) => u.email == 'tv@vvu.demo');
      await DataService.setUserActive(tv, false);
      await AuthService.logout();
      expect(() => AuthService.login('tv@vvu.demo', 'password1'), throwsA(isA<AuthException>()));
    });

    test('registration requires an ID from the registry, and only once', () async {
      await expectLater(
        AuthService.registerWithId(idNumber: 'NOPE999', name: 'X Y', email: 'x@vvu.demo', phone: '0200000000', password: 'password1'),
        throwsA(isA<AuthException>()),
      );
      await AuthService.registerWithId(idNumber: '223it0100946', name: 'Ezekiel Kumah', email: 'ezekiel@vvu.demo', phone: '0200000000', password: 'password1');
      expect(Session.user, isNull); // gate sets it; check profile directly
      final reg = await Backend.db.collection(Col.idRegistry).doc('223IT0100946').get();
      expect(reg.data()!['claimedBy'], isNotNull);
      await AuthService.logout();
      await expectLater(
        AuthService.registerWithId(idNumber: '223IT0100946', name: 'Someone Else', email: 'other@vvu.demo', phone: '0200000000', password: 'password1'),
        throwsA(isA<AuthException>()),
      );
      final u = await AuthService.login('ezekiel@vvu.demo', 'password1');
      expect(u.role, Roles.student);
    });

    test('change password', () async {
      await AuthService.login('student@vvu.demo', 'demo1234');
      await AuthService.changePassword('demo1234', 'newpass123');
      await AuthService.logout();
      await AuthService.login('student@vvu.demo', 'newpass123');
      await AuthService.changePassword('newpass123', 'demo1234');
    });
  });

  group('SOS, reporting and incident management (4.2.2 – 4.2.7)', () {
    test('SOS alerts security, tracks location, and reporter can mark safe', () async {
      final student = await AuthService.login('student@vvu.demo', 'demo1234');
      final id = await IncidentService.createSos(student, const LatLng(5.796, -0.124));
      await IncidentService.updateLiveLocation(id, const LatLng(5.797, -0.125));
      var i = (await IncidentService.watch(id).first)!;
      expect(i.isSos, isTrue);
      expect(i.liveTracking, isTrue);
      expect(i.location!.latitude, closeTo(5.797, 1e-9));

      await AuthService.logout();
      final officer = await AuthService.login('officer@vvu.demo', 'demo1234');
      final alerts = await NotificationService.forUser(officer).first;
      expect(alerts.any((n) => n.incidentId == id && n.audience == 'security'), isTrue);
      final open = await IncidentService.open().first;
      expect(open.any((x) => x.id == id), isTrue);

      await AuthService.logout();
      await AuthService.login('student@vvu.demo', 'demo1234');
      await IncidentService.markSafe(i);
      i = (await IncidentService.watch(id).first)!;
      expect(i.status, IncidentStatus.resolved);
      expect(i.liveTracking, isFalse);
    });

    test('report → officer assigns team & resolves → reporter notified, timeline kept', () async {
      final student = await AuthService.login('student@vvu.demo', 'demo1234');
      final id = await IncidentService.createReport(
        user: student,
        category: 'Theft',
        description: 'Bag stolen at the cafeteria.',
        media: const [],
        location: const LatLng(5.7955, -0.1240),
        locationNote: 'Cafeteria',
      );
      expect((await IncidentService.mine(student.uid).first).any((x) => x.id == id), isTrue);

      await AuthService.logout();
      await AuthService.login('officer@vvu.demo', 'demo1234');
      final teams = await DataService.teams().first;
      var i = (await IncidentService.watch(id).first)!;
      await IncidentService.updateStatus(i, IncidentStatus.assigned, 'On our way', team: teams.first);
      i = (await IncidentService.watch(id).first)!;
      expect(i.assignedTeamName, teams.first.name);
      await IncidentService.updateStatus(i, IncidentStatus.resolved, 'Bag recovered');
      i = (await IncidentService.watch(id).first)!;
      expect(i.status, IncidentStatus.resolved);
      expect(i.resolvedAt, isNotNull);

      final timeline = await IncidentService.updates(id).first;
      expect(timeline.length, 3);

      await AuthService.logout();
      final s = await AuthService.login('student@vvu.demo', 'demo1234');
      final mine = await NotificationService.forUser(s).first;
      expect(mine.where((n) => n.incidentId == id).length, 2);
    });

    test('emergency contacts: add, edit, remove (4.2.5)', () async {
      final s = await AuthService.login('student@vvu.demo', 'demo1234');
      final before = (await DataService.contactsOnce(s.uid)).length;
      await DataService.saveContact(s.uid, name: 'Uncle Joe', phone: '0201112222', relation: 'Uncle');
      var list = await DataService.contactsOnce(s.uid);
      expect(list.length, before + 1);
      final c = list.firstWhere((x) => x.name == 'Uncle Joe');
      await DataService.saveContact(s.uid, id: c.id, name: 'Uncle Joseph', phone: '0201112222', relation: 'Uncle');
      list = await DataService.contactsOnce(s.uid);
      expect(list.any((x) => x.name == 'Uncle Joseph'), isTrue);
      await DataService.deleteContact(s.uid, c.id);
      expect((await DataService.contactsOnce(s.uid)).length, before);
    });

    test('announcement reaches every user (4.2.6)', () async {
      await AuthService.login('admin@vvu.demo', 'demo1234');
      await NotificationService.announce('Test drill', 'Drill at 3 pm');
      await AuthService.logout();
      final s = await AuthService.login('student@vvu.demo', 'demo1234');
      final list = await NotificationService.forUser(s).first;
      expect(list.any((n) => n.title == 'Test drill' && n.isAnnouncement), isTrue);
    });

    test('ID registry import and settings save (4.2.8 / 4.2.12)', () async {
      await AuthService.login('admin@vvu.demo', 'demo1234');
      final n = await DataService.importRegistry('ID,Name,Role\n224IT001, Ama Test, student\nSTF999;Kofi Staff;staff');
      expect(n, 2);
      final staff = await Backend.db.collection(Col.idRegistry).doc('STF999').get();
      expect(staff.data()!['role'], Roles.staff);
      await DataService.saveSettings(const AppSettings(securityPhone: '+233111', sosMessage: 'Help', locationIntervalSeconds: 15));
      expect((await DataService.settingsOnce()).securityPhone, '+233111');
    });
  });

  group('Screens render', () {
    testWidgets('login screen shows demo panel', (t) async {
      await t.pumpWidget(app(const AuthGate()));
      await pumpFor(t);
      expect(find.text('DEMO MODE'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
    });

    testWidgets('student app: SOS home and every tab', (t) async {
      await t.runAsync(() => AuthService.login('student@vvu.demo', 'demo1234'));
      await t.pumpWidget(app(const AuthGate()));
      await pumpFor(t, 1500);
      expect(find.text('SOS'), findsWidgets);
      expect(find.text('HOLD TO SEND'), findsOneWidget);
      for (final tab in ['Report', 'History', 'Alerts', 'Profile']) {
        await t.tap(find.text(tab).last);
        await pumpFor(t, 1000);
      }
      expect(find.text('Emergency contacts'), findsOneWidget);
      expect(find.text('Mrs. Mensah'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('officer app: active incidents list', (t) async {
      await t.runAsync(() => AuthService.login('officer@vvu.demo', 'demo1234'));
      await t.pumpWidget(app(const AuthGate()));
      await pumpFor(t, 1500);
      expect(find.text('Active incidents'), findsOneWidget);
      expect(find.text('SOS emergency'), findsWidgets);
      expect(t.takeException(), isNull);
    });

    testWidgets('manage panel follows the live status (no accidental revert)', (t) async {
      t.view.physicalSize = const Size(1600, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() => AuthService.login('officer@vvu.demo', 'demo1234'));
      final open = await t.runAsync(() => IncidentService.open().first);
      final sos = open!.firstWhere((i) => i.isSos && i.status == IncidentStatus.pending);
      await t.pumpWidget(app(Scaffold(body: IncidentDetail(incidentId: sos.id))));
      await pumpFor(t, 1000);
      expect(find.text('Pending'), findsWidgets);
      final teams = await t.runAsync(() => DataService.teams().first);
      await t.runAsync(() => IncidentService.updateStatus(sos, IncidentStatus.assigned, '', team: teams!.first));
      await pumpFor(t, 1000);
      // Both the badge and the Status box must now say "Assigned"; nothing says "Pending".
      expect(find.text('Assigned'), findsNWidgets(2));
      expect(find.text('Pending'), findsNothing);
    });

    testWidgets('admin dashboard: every page opens', (t) async {
      t.view.physicalSize = const Size(1600, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() => AuthService.login('admin@vvu.demo', 'demo1234'));
      await t.pumpWidget(app(const AdminShell()));
      await pumpFor(t, 1500);
      expect(find.text('ACTIVE SOS ALERTS'), findsOneWidget);
      for (final page in ['Incidents', 'Reports & Analytics', 'Announcements', 'Users', 'ID Registry', 'Response Teams', 'Audit Logs', 'Settings']) {
        await t.tap(find.text(page).first);
        await pumpFor(t, 1500);
        expect(t.takeException(), isNull, reason: 'page $page');
      }
    });
  });
}
