import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/app_user.dart';
import '../models/misc_models.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';

/// User management (requirement 4.2.8): create accounts, change roles,
/// assign officers to teams, activate / deactivate.
class UsersPage extends StatefulWidget {
  const UsersPage({super.key});
  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late final Stream<List<AppUser>> _users = DataService.users();
  late final Stream<List<Team>> _teams = DataService.teams();
  String _q = '';
  String _role = 'all';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 280,
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, email, ID…', isDense: true),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
          ),
          SizedBox(
            width: 200,
            child: DropdownButtonFormField<String>(
              initialValue: _role,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Role', isDense: true),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('All roles')),
                for (final r in Roles.all) DropdownMenuItem(value: r, child: Text(Roles.label(r))),
              ],
              onChanged: (v) => setState(() => _role = v!),
            ),
          ),
          FilledButton.icon(onPressed: () => _create(context), icon: const Icon(Icons.person_add), label: const Text('Create account')),
        ]),
      ),
      Expanded(
        child: StreamView<List<Team>>(
          stream: _teams,
          builder: (context, teams) => StreamView<List<AppUser>>(
            stream: _users,
            builder: (context, all) {
              final list = all.where((u) {
                if (_role != 'all' && u.role != _role) return false;
                if (_q.isNotEmpty && !'${u.name} ${u.email} ${u.idNumber} ${u.phone}'.toLowerCase().contains(_q)) return false;
                return true;
              }).toList();
              if (list.isEmpty) return const EmptyState(Icons.people_outline, 'No users found.');
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Card(
                  child: SizedBox(
                    width: double.infinity,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Name')),
                          DataColumn(label: Text('ID number')),
                          DataColumn(label: Text('Email / phone')),
                          DataColumn(label: Text('Role')),
                          DataColumn(label: Text('Team')),
                          DataColumn(label: Text('Active')),
                        ],
                        rows: [for (final u in list) _row(u, teams)],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }

  DataRow _row(AppUser u, List<Team> teams) {
    final isMe = u.uid == Session.user?.uid;
    return DataRow(cells: [
      DataCell(Text(u.name)),
      DataCell(Text(u.idNumber.isEmpty ? '—' : u.idNumber)),
      DataCell(Text('${u.email}\n${u.phone}')),
      DataCell(DropdownButton<String>(
        value: u.role,
        underline: const SizedBox.shrink(),
        items: [for (final r in Roles.all) DropdownMenuItem(value: r, child: Text(Roles.label(r)))],
        onChanged: isMe
            ? null
            : (r) async {
                if (r == null || r == u.role) return;
                if (await confirm(context, 'Change role?', 'Make ${u.name} a ${Roles.label(r)}?')) {
                  await DataService.setUserRole(u, r);
                }
              },
      )),
      DataCell(u.role == Roles.security
          ? DropdownButton<String?>(
              value: teams.any((t) => t.id == u.teamId) ? u.teamId : null,
              hint: const Text('None'),
              underline: const SizedBox.shrink(),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('None')),
                for (final t in teams) DropdownMenuItem<String?>(value: t.id, child: Text(t.name)),
              ],
              onChanged: (id) async {
                await DataService.setUserTeam(u, id);
                for (final t in teams) {
                  final has = t.memberIds.contains(u.uid);
                  if (t.id == id && !has) await DataService.setTeamMembers(t, [...t.memberIds, u.uid]);
                  if (t.id != id && has) await DataService.setTeamMembers(t, t.memberIds.where((m) => m != u.uid).toList());
                }
              },
            )
          : const Text('—')),
      DataCell(Switch(
        value: u.active,
        onChanged: isMe
            ? null
            : (v) async {
                if (await confirm(context, v ? 'Activate account?' : 'Deactivate account?',
                    v ? '${u.name} will be able to log in again.' : '${u.name} will no longer be able to use the system.')) {
                  await DataService.setUserActive(u, v);
                }
              },
      )),
    ]);
  }

  Future<void> _create(BuildContext context) async {
    final form = GlobalKey<FormState>();
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final id = TextEditingController();
    final password = TextEditingController();
    var role = Roles.security;
    var busy = false;
    await showDialog(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setD) => AlertDialog(
          title: const Text('Create account'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: form,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: [for (final r in Roles.all) DropdownMenuItem(value: r, child: Text(Roles.label(r)))],
                  onChanged: (v) => setD(() => role = v!),
                ),
                const SizedBox(height: 12),
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Full name'), validator: (v) => (v ?? '').trim().length < 3 ? 'Required' : null),
                const SizedBox(height: 12),
                TextFormField(controller: email, decoration: const InputDecoration(labelText: 'Email'), validator: (v) => (v ?? '').contains('@') ? null : 'Valid email required'),
                const SizedBox(height: 12),
                TextFormField(controller: phone, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 12),
                TextFormField(controller: id, decoration: const InputDecoration(labelText: 'Staff / Visitor ID (optional)')),
                const SizedBox(height: 12),
                TextFormField(
                  controller: password,
                  decoration: const InputDecoration(labelText: 'Temporary password', helperText: 'Ask the user to change it after first login'),
                  validator: (v) => (v ?? '').length < 8 ? 'At least 8 characters' : null,
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(d), child: const Text('Cancel')),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!form.currentState!.validate()) return;
                      setD(() => busy = true);
                      try {
                        await AuthService.adminCreateUser(
                          name: name.text,
                          email: email.text,
                          phone: phone.text,
                          password: password.text,
                          role: role,
                          idNumber: id.text,
                        );
                        if (d.mounted) Navigator.pop(d);
                        if (context.mounted) showSnack(context, 'Account created for ${name.text.trim()}.');
                      } catch (e) {
                        setD(() => busy = false);
                        if (context.mounted) showSnack(context, '$e', error: true);
                      }
                    },
              child: Text(busy ? 'Creating…' : 'Create'),
            ),
          ],
        ),
      ),
    );
  }
}
