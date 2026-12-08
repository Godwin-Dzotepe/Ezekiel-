import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/incident.dart';
import '../services/incident_service.dart';
import '../widgets/common.dart';
import '../widgets/incident_detail.dart';
import 'my_reports_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'report_screen.dart';

/// Mobile app for campus security officers: receive SOS alerts and reports,
/// see live locations, navigate and update incidents.
class OfficerShell extends StatefulWidget {
  const OfficerShell({super.key});
  @override
  State<OfficerShell> createState() => _OfficerShellState();
}

class _OfficerShellState extends State<OfficerShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    const titles = ['Active incidents', 'Live map', 'Log incident', 'Alerts', 'Profile'];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_tab])),
      body: IndexedStack(index: _tab, children: [
        const _ActiveList(),
        const _LiveMap(),
        ReportScreen(onSubmitted: () => setState(() => _tab = 0)),
        const NotificationsScreen(),
        const ProfileScreen(),
      ]),
      bottomNavigationBar: StreamBuilder<List<Incident>>(
        stream: IncidentService.open(),
        builder: (context, s) {
          final sos = (s.data ?? []).where((i) => i.isSos).length;
          return NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(
                icon: Badge(isLabelVisible: sos > 0, label: Text('$sos'), child: const Icon(Icons.warning_amber)),
                label: 'Active',
              ),
              const NavigationDestination(icon: Icon(Icons.map), label: 'Map'),
              const NavigationDestination(icon: Icon(Icons.edit_note), label: 'Log'),
              const NavigationDestination(icon: Icon(Icons.notifications), label: 'Alerts'),
              const NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
            ],
          );
        },
      ),
    );
  }
}

class _ActiveList extends StatelessWidget {
  const _ActiveList();

  @override
  Widget build(BuildContext context) => StreamView<List<Incident>>(
        stream: IncidentService.open(),
        builder: (context, list) {
          if (list.isEmpty) return const EmptyState(Icons.verified_user, 'No active incidents. All clear.');
          // SOS alerts first, then newest.
          final sorted = [...list]..sort((a, b) {
              if (a.isSos != b.isSos) return a.isSos ? -1 : 1;
              return (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now());
            });
          return ListView.separated(
            itemCount: sorted.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, k) => IncidentTile(
              incident: sorted[k],
              showReporter: true,
              tileColor: sorted[k].isSos && sorted[k].status == IncidentStatus.pending ? Colors.red.shade50 : null,
            ),
          );
        },
      );
}

class _LiveMap extends StatelessWidget {
  const _LiveMap();

  @override
  Widget build(BuildContext context) => StreamView<List<Incident>>(
        stream: IncidentService.open(),
        builder: (context, list) {
          final withLoc = list.where((i) => i.location != null).toList();
          return PinMap(
            center: kCampusCenter,
            zoom: 16,
            pins: [
              for (final i in withLoc)
                MapPin(
                  i.location!,
                  '${i.category} – ${i.reporterName}',
                  color: i.isSos ? Colors.red : Colors.orange,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(i.category)), body: IncidentDetail(incidentId: i.id))),
                  ),
                ),
            ],
          );
        },
      );
}
