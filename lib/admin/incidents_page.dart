import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/incident.dart';
import '../services/incident_service.dart';
import '../widgets/common.dart';
import 'admin_shell.dart';

/// All incidents with search and filters (requirement 4.2.7 / 4.2.11).
class IncidentsPage extends StatefulWidget {
  const IncidentsPage({super.key});
  @override
  State<IncidentsPage> createState() => _IncidentsPageState();
}

class _IncidentsPageState extends State<IncidentsPage> {
  late final Stream<List<Incident>> _stream = IncidentService.all(limit: 2000);
  String _status = 'all';
  String _kind = 'all';
  String _category = 'all';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 280,
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, description, place…', isDense: true),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
          ),
          _drop('Status', _status, {'all': 'All statuses', for (final s in IncidentStatus.all) s: IncidentStatus.label(s)}, (v) => _status = v),
          _drop('Type', _kind, const {'all': 'SOS + reports', 'sos': 'SOS only', 'report': 'Reports only'}, (v) => _kind = v),
          _drop('Category', _category, {'all': 'All categories', IncidentCategory.sos: IncidentCategory.sos, for (final c in IncidentCategory.all) c: c},
              (v) => _category = v),
        ]),
      ),
      Expanded(
        child: StreamView<List<Incident>>(
          stream: _stream,
          builder: (context, all) {
            final list = all.where((i) {
              if (_status != 'all' && i.status != _status) return false;
              if (_kind != 'all' && i.kind != _kind) return false;
              if (_category != 'all' && i.category != _category) return false;
              if (_q.isNotEmpty) {
                final hay = '${i.reporterName} ${i.description} ${i.locationNote} ${i.category} ${i.assignedTeamName ?? ''}'.toLowerCase();
                if (!hay.contains(_q)) return false;
              }
              return true;
            }).toList();
            if (list.isEmpty) return const EmptyState(Icons.search_off, 'No incidents match these filters.');
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Card(
                child: SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      showCheckboxColumn: false,
                      columns: const [
                        DataColumn(label: Text('Type')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Category')),
                        DataColumn(label: Text('Reported by')),
                        DataColumn(label: Text('Date')),
                        DataColumn(label: Text('Place')),
                        DataColumn(label: Text('Team')),
                      ],
                      rows: [
                        for (final i in list)
                          DataRow(
                            onSelectChanged: (_) => openIncidentPage(context, i.id, i.category),
                            cells: [
                              DataCell(i.isSos ? const SosBadge() : const Text('Report')),
                              DataCell(StatusChip(i.status)),
                              DataCell(Text(i.category)),
                              DataCell(Text('${i.reporterName}\n${Roles.label(i.reporterRole)}')),
                              DataCell(Text(fmtDate(i.createdAt))),
                              DataCell(SizedBox(width: 180, child: Text(i.locationNote.isEmpty ? (i.location != null ? 'GPS' : '—') : i.locationNote, overflow: TextOverflow.ellipsis))),
                              DataCell(Text(i.assignedTeamName ?? '—')),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }

  Widget _drop(String label, String value, Map<String, String> items, void Function(String) set) => SizedBox(
        width: 200,
        child: DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          isDense: true,
          decoration: InputDecoration(labelText: label, isDense: true),
          items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => set(v!)),
        ),
      );
}
