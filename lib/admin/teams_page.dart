import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/misc_models.dart';
import '../services/data_service.dart';
import '../widgets/common.dart';

/// Response teams that incidents can be assigned to (requirement 4.2.7).
class TeamsPage extends StatefulWidget {
  const TeamsPage({super.key});
  @override
  State<TeamsPage> createState() => _TeamsPageState();
}

class _TeamsPageState extends State<TeamsPage> {
  late final Stream<List<Team>> _teams = DataService.teams();
  late final Stream<List<AppUser>> _users = DataService.users();

  Future<void> _edit([Team? t]) async {
    final name = TextEditingController(text: t?.name);
    final desc = TextEditingController(text: t?.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t == null ? 'New response team' : 'Edit team'),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Team name (e.g. Main Gate Patrol)')),
            const SizedBox(height: 12),
            TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description / area covered')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await DataService.saveTeam(id: t?.id, name: name.text, description: desc.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamView<List<AppUser>>(
      stream: _users,
      builder: (context, users) => StreamView<List<Team>>(
        stream: _teams,
        builder: (context, teams) => ListView(padding: const EdgeInsets.all(24), children: [
          Row(children: [
            const Expanded(child: Text('Assign security officers to a team from the Users page.', style: TextStyle(color: Colors.grey))),
            FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('New team')),
          ]),
          const SizedBox(height: 12),
          if (teams.isEmpty) const EmptyState(Icons.groups_outlined, 'No response teams yet.'),
          for (final t in teams)
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.groups)),
                title: Text(t.name),
                subtitle: Text([
                  if (t.description.isNotEmpty) t.description,
                  'Members: ${users.where((u) => t.memberIds.contains(u.uid)).map((u) => u.name).join(', ').ifEmpty('none')}',
                ].join('\n')),
                isThreeLine: true,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(t)),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirm(context, 'Delete team?', 'Delete "${t.name}"?', ok: 'Delete')) await DataService.deleteTeam(t);
                    },
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
