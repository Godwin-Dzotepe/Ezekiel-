import 'package:flutter/material.dart';

import '../models/misc_models.dart';
import '../services/audit_service.dart';
import '../widgets/common.dart';

/// Audit trail of user activity (requirement 4.2.12).
class AuditPage extends StatefulWidget {
  const AuditPage({super.key});
  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  late final Stream<List<AuditLog>> _stream = AuditService.recent(limit: 500);
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 320,
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search user or action', isDense: true),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
          ),
        ),
      ),
      Expanded(
        child: StreamView<List<AuditLog>>(
          stream: _stream,
          builder: (context, all) {
            final list = all.where((l) => _q.isEmpty || '${l.actorName} ${l.action} ${l.details}'.toLowerCase().contains(_q)).toList();
            if (list.isEmpty) return const EmptyState(Icons.history, 'No activity recorded.');
            return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, k) {
                final l = list[k];
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.history),
                  title: Text(l.details),
                  subtitle: Text('${l.actorName} · ${l.action}'),
                  trailing: Text(fmtDate(l.at)),
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}
