import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/incident.dart';
import '../services/incident_service.dart';
import '../widgets/common.dart';
import 'admin_shell.dart';

/// Security dashboard (requirement 4.2.9): live alerts, recent incidents, statistics.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamView<List<Incident>>(
      stream: IncidentService.all(limit: 1000),
      builder: (context, all) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final open = all.where((i) => i.isOpen).toList();
        final activeSos = open.where((i) => i.isSos).toList();
        final todayCount = all.where((i) => i.createdAt != null && i.createdAt!.isAfter(today)).length;
        final resolved30 = all
            .where((i) => i.resolvedAt != null && i.createdAt != null && i.resolvedAt!.isAfter(now.subtract(const Duration(days: 30))))
            .toList();
        final avgMins = resolved30.isEmpty
            ? null
            : resolved30.map((i) => i.resolvedAt!.difference(i.createdAt!).inMinutes).reduce((a, b) => a + b) / resolved30.length;

        final tiles = [
          _Stat('Active SOS', '${activeSos.length}', Icons.sos, activeSos.isEmpty ? Colors.green : Colors.red),
          _Stat('Open incidents', '${open.length}', Icons.pending_actions, Colors.orange),
          _Stat('Reported today', '$todayCount', Icons.today, kPrimaryBlue),
          _Stat('Avg. time to resolve (30 d)', avgMins == null ? '—' : _mins(avgMins), Icons.timer, Colors.teal),
        ];

        return ListView(padding: const EdgeInsets.all(24), children: [
          if (activeSos.isNotEmpty)
            Card(
              color: Colors.red.shade50,
              child: Column(children: [
                const ListTile(
                  leading: Icon(Icons.warning, color: Colors.red),
                  title: Text('ACTIVE SOS ALERTS', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                ),
                for (final i in activeSos)
                  ListTile(
                    title: Text('${i.reporterName} · ${i.reporterPhone}'),
                    subtitle: Text('${timeAgo(i.createdAt)} · ${i.liveTracking ? 'live location ON (${timeAgo(i.locationUpdatedAt)})' : 'not tracking'}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      StatusChip(i.status),
                      const SizedBox(width: 8),
                      FilledButton(onPressed: () => openIncidentPage(context, i.id, 'SOS – ${i.reporterName}'), child: const Text('Respond')),
                    ]),
                  ),
              ]),
            ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth > 1100 ? 4 : (c.maxWidth > 600 ? 2 : 1);
              return GridView(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisExtent: 112,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: tiles,
              );
            },
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, c) {
            final map = Card(
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: 420,
                child: PinMap(
                  center: kCampusCenter,
                  zoom: 16,
                  pins: [
                    for (final i in open.where((i) => i.location != null))
                      MapPin(i.location!, '${i.category} – ${i.reporterName}',
                          color: i.isSos ? Colors.red : Colors.orange, onTap: () => openIncidentPage(context, i.id, i.category)),
                  ],
                ),
              ),
            );
            final recent = Card(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const ListTile(title: Text('Recent incidents', style: TextStyle(fontWeight: FontWeight.bold))),
                if (all.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No incidents yet.')),
                for (final i in all.take(8))
                  ListTile(
                    dense: true,
                    leading: Icon(i.isSos ? Icons.sos : Icons.report, color: i.isSos ? Colors.red : Colors.blueGrey),
                    title: Text(i.category),
                    subtitle: Text('${i.reporterName} · ${timeAgo(i.createdAt)}'),
                    trailing: StatusChip(i.status),
                    onTap: () => openIncidentPage(context, i.id, i.category),
                  ),
              ]),
            );
            if (c.maxWidth > 1000) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: map),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: recent),
              ]);
            }
            return Column(children: [map, const SizedBox(height: 12), recent]);
          }),
        ]);
      },
    );
  }

  static String _mins(double m) => m < 60 ? '${m.round()} min' : '${(m / 60).toStringAsFixed(1)} h';
}

const kPrimaryBlue = Color(0xFF0D3B66);

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _Stat(this.label, this.value, this.icon, this.color);

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(radius: 26, backgroundColor: color.withValues(alpha: 0.12), child: Icon(icon, color: color)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                ),
                Text(label, style: const TextStyle(color: Colors.black54), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      );
}
