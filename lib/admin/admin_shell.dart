import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../services/session.dart';
import '../widgets/incident_detail.dart';
import 'analytics_page.dart';
import 'announcements_page.dart';
import 'audit_page.dart';
import 'dashboard_page.dart';
import 'incidents_page.dart';
import 'registry_page.dart';
import 'settings_page.dart';
import 'teams_page.dart';
import 'users_page.dart';

class _Section {
  final String title;
  final IconData icon;
  final Widget page;
  final bool adminOnly;
  const _Section(this.title, this.icon, this.page, {this.adminOnly = false});
}

/// Web dashboard (Flutter Web) for administrators and security supervisors.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final me = Session.user!;
    final sections = [
      const _Section('Dashboard', Icons.dashboard, DashboardPage()),
      const _Section('Incidents', Icons.report, IncidentsPage()),
      const _Section('Reports & Analytics', Icons.insights, AnalyticsPage()),
      const _Section('Announcements', Icons.campaign, AnnouncementsPage()),
      const _Section('Users', Icons.people, UsersPage(), adminOnly: true),
      const _Section('ID Registry', Icons.badge, RegistryPage(), adminOnly: true),
      const _Section('Response Teams', Icons.groups, TeamsPage(), adminOnly: true),
      const _Section('Audit Logs', Icons.history, AuditPage(), adminOnly: true),
      const _Section('Settings', Icons.settings, SettingsPage(), adminOnly: true),
    ].where((s) => !s.adminOnly || me.isAdmin).toList();
    if (_index >= sections.length) _index = 0;
    final wide = MediaQuery.of(context).size.width >= 1000;

    final nav = NavigationRail(
      extended: wide,
      minExtendedWidth: 290,
      backgroundColor: kPrimary,
      selectedIndex: _index,
      onDestinationSelected: (i) => setState(() => _index = i),
      indicatorColor: Colors.white24,
      selectedIconTheme: const IconThemeData(color: Colors.white),
      unselectedIconTheme: const IconThemeData(color: Colors.white70),
      selectedLabelTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: wide
            ? const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.shield, color: Colors.white, size: 32),
                SizedBox(width: 8),
                Text('VVU Safety', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              ])
            : const Icon(Icons.shield, color: Colors.white, size: 32),
      ),
      destinations: [
        for (final s in sections) NavigationRailDestination(icon: Icon(s.icon), label: Text(s.title)),
      ],
    );

    return Scaffold(
      body: Row(children: [
        SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height),
            child: IntrinsicHeight(child: nav),
          ),
        ),
        Expanded(
          child: Column(children: [
            Material(
              elevation: 1,
              child: SizedBox(
                height: 60,
                child: Row(children: [
                  const SizedBox(width: 24),
                  Expanded(
                    child: Text(sections[_index].title, style: Theme.of(context).textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (Backend.demo)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Chip(avatar: Icon(Icons.science, size: 18), label: Text('Demo mode – sample data'), backgroundColor: Color(0xFFFFF8E1)),
                    ),
                  Flexible(child: Text('${me.name} · ${Roles.label(me.role)}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  IconButton(tooltip: 'Log out', icon: const Icon(Icons.logout), onPressed: AuthService.logout),
                  const SizedBox(width: 16),
                ]),
              ),
            ),
            Expanded(child: sections[_index].page),
          ]),
        ),
      ]),
    );
  }
}

/// Opens an incident in a full page inside the dashboard.
void openIncidentPage(BuildContext context, String id, String title) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: IncidentDetail(incidentId: id))),
  );
}
