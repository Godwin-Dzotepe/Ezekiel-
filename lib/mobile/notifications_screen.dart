import 'package:flutter/material.dart';

import '../models/misc_models.dart';
import '../services/notification_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';
import '../widgets/incident_detail.dart';

/// Security alerts, incident updates and campus announcements (4.2.6).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamView<List<AppNotification>>(
      stream: NotificationService.forUser(Session.user!),
      builder: (context, list) {
        if (list.isEmpty) return const EmptyState(Icons.notifications_none, 'No alerts or announcements yet.');
        return ListView.separated(
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, k) {
            final n = list[k];
            return ListTile(
              leading: Icon(
                n.isAnnouncement ? Icons.campaign : (n.audience == 'security' ? Icons.warning_amber : Icons.info),
                color: n.isAnnouncement ? Colors.orange : (n.audience == 'security' ? Colors.red : Colors.blue),
              ),
              title: Text(n.title),
              subtitle: Text('${n.body}\n${timeAgo(n.createdAt)}'),
              isThreeLine: true,
              onTap: n.incidentId == null
                  ? null
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(appBar: AppBar(title: const Text('Incident')), body: IncidentDetail(incidentId: n.incidentId!)),
                        ),
                      ),
            );
          },
        );
      },
    );
  }
}
