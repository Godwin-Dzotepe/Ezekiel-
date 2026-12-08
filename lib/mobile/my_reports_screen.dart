import 'package:flutter/material.dart';

import '../models/incident.dart';
import '../services/incident_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';
import '../widgets/incident_detail.dart';

/// A user's own SOS alerts and reports with their current status.
class MyReportsScreen extends StatelessWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamView<List<Incident>>(
      stream: IncidentService.mine(Session.user!.uid),
      builder: (context, list) {
        if (list.isEmpty) return const EmptyState(Icons.inbox, 'You have not reported anything yet.');
        return ListView.separated(
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, k) => IncidentTile(incident: list[k]),
        );
      },
    );
  }
}

class IncidentTile extends StatelessWidget {
  final Incident incident;
  final bool showReporter;
  final Color? tileColor;
  const IncidentTile({super.key, required this.incident, this.showReporter = false, this.tileColor});

  @override
  Widget build(BuildContext context) {
    final i = incident;
    return ListTile(
      tileColor: tileColor,
      leading: CircleAvatar(
        backgroundColor: i.isSos ? Colors.red : Colors.blueGrey,
        child: Icon(i.isSos ? Icons.sos : Icons.report, color: Colors.white),
      ),
      title: Text(i.category),
      subtitle: Text(
        [if (showReporter) i.reporterName, timeAgo(i.createdAt), if (i.locationNote.isNotEmpty) i.locationNote].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: StatusChip(i.status),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(i.category)), body: IncidentDetail(incidentId: i.id))),
      ),
    );
  }
}
