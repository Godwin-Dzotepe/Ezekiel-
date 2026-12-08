import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/misc_models.dart';
import '../services/data_service.dart';
import '../widgets/common.dart';

/// The list of valid VVU student / staff ID numbers. Only IDs in this
/// registry can self-register in the mobile app (student ID authentication).
class RegistryPage extends StatefulWidget {
  const RegistryPage({super.key});
  @override
  State<RegistryPage> createState() => _RegistryPageState();
}

class _RegistryPageState extends State<RegistryPage> {
  late final Stream<List<RegistryEntry>> _stream = DataService.registry();
  String _q = '';

  Future<void> _import() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Add ID numbers'),
        content: SizedBox(
          width: 520,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('One person per line: ID, Full name, role (student or staff).\n'
                'You can paste straight from Excel.'),
            const SizedBox(height: 8),
            TextField(
              controller: c,
              maxLines: 12,
              decoration: const InputDecoration(hintText: '223IT0100946, Ezekiel Agoe Kumah, student\nSTF0042, Jane Mensah, staff'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Import')),
        ],
      ),
    );
    if (ok != true || c.text.trim().isEmpty) return;
    try {
      final n = await DataService.importRegistry(c.text);
      if (mounted) showSnack(context, '$n ID numbers added/updated.');
    } catch (e) {
      if (mounted) showSnack(context, 'Import failed: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 280,
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search ID or name', isDense: true),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
          ),
          FilledButton.icon(onPressed: _import, icon: const Icon(Icons.upload), label: const Text('Add / import IDs')),
        ]),
      ),
      Expanded(
        child: StreamView<List<RegistryEntry>>(
          stream: _stream,
          builder: (context, all) {
            final list = all.where((e) => _q.isEmpty || '${e.idNumber} ${e.name}'.toLowerCase().contains(_q)).toList();
            if (list.isEmpty) {
              return const EmptyState(Icons.badge_outlined, 'No ID numbers yet. Import the university student and staff ID list so people can register.');
            }
            final claimed = all.where((e) => e.claimedBy != null).length;
            return ListView(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8), children: [
              Text('${all.length} IDs in registry · $claimed registered in the app', style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 8),
              Card(
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('ID number')),
                    DataColumn(label: Text('Name')),
                    DataColumn(label: Text('Role')),
                    DataColumn(label: Text('Registered?')),
                    DataColumn(label: Text('')),
                  ],
                  rows: [
                    for (final e in list)
                      DataRow(cells: [
                        DataCell(Text(e.idNumber)),
                        DataCell(Text(e.name)),
                        DataCell(Text(Roles.label(e.role))),
                        DataCell(e.claimedBy != null
                            ? const Row(children: [Icon(Icons.check_circle, color: Colors.green, size: 18), SizedBox(width: 4), Text('Yes')])
                            : const Text('Not yet')),
                        DataCell(IconButton(
                          tooltip: 'Remove from registry',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(context, 'Remove ID?', 'Remove ${e.idNumber} from the registry? Existing accounts are not deleted.', ok: 'Remove')) {
                              await DataService.deleteRegistry(e.idNumber);
                            }
                          },
                        )),
                      ]),
                  ],
                ),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}
