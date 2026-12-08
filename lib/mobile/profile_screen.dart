import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/app_user.dart';
import '../models/misc_models.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';

/// Profile, emergency contacts (4.2.5) and password change (4.2.1).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamView<AppUser?>(
      stream: AuthService.profile(Session.user!.uid),
      builder: (context, user) {
        if (user == null) return const SizedBox.shrink();
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text(user.name.isEmpty ? '?' : user.name[0].toUpperCase())),
              title: Text(user.name),
              subtitle: Text('${Roles.label(user.role)}${user.idNumber.isEmpty ? '' : ' · ${user.idNumber}'}\n${user.email}\n${user.phone}'),
              isThreeLine: true,
              trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _editProfile(context)),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Text('Emergency contacts', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            TextButton.icon(onPressed: () => _editContact(context), icon: const Icon(Icons.add), label: const Text('Add')),
          ]),
          const Text('These people get a text with your location when you send an SOS.', style: TextStyle(color: Colors.grey)),
          StreamView<List<EmergencyContact>>(
            stream: DataService.contacts(user.uid),
            builder: (context, list) => Column(children: [
              if (list.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No contacts yet.')),
              for (final c in list)
                ListTile(
                  leading: const Icon(Icons.contact_phone),
                  title: Text(c.name),
                  subtitle: Text('${c.relation.isEmpty ? '' : '${c.relation} · '}${c.phone}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') _editContact(context, c);
                      if (v == 'delete' && await confirm(context, 'Remove contact?', 'Remove ${c.name}?', ok: 'Remove')) {
                        await DataService.deleteContact(user.uid, c.id);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Remove')),
                    ],
                  ),
                ),
            ]),
          ),
          const Divider(height: 32),
          ListTile(leading: const Icon(Icons.lock_reset), title: const Text('Change password'), onTap: () => _changePassword(context)),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Log out', style: TextStyle(color: Colors.red)),
            onTap: () async {
              if (await confirm(context, 'Log out?', 'You will stop receiving alerts on this phone.', ok: 'Log out')) {
                await AuthService.logout();
              }
            },
          ),
        ]);
      },
    );
  }

  Future<void> _editProfile(BuildContext context) async {
    final u = Session.user!;
    final name = TextEditingController(text: u.name);
    final phone = TextEditingController(text: u.phone);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')),
          const SizedBox(height: 12),
          TextField(controller: phone, decoration: const InputDecoration(labelText: 'Phone'), keyboardType: TextInputType.phone),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await DataService.updateProfile(u.uid, name: name.text, phone: phone.text);
    }
  }

  Future<void> _editContact(BuildContext context, [EmergencyContact? c]) async {
    final uid = Session.user!.uid;
    final name = TextEditingController(text: c?.name);
    final phone = TextEditingController(text: c?.phone);
    final relation = TextEditingController(text: c?.relation);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(c == null ? 'Add emergency contact' : 'Edit contact'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(controller: phone, decoration: const InputDecoration(labelText: 'Phone number'), keyboardType: TextInputType.phone),
          const SizedBox(height: 12),
          TextField(controller: relation, decoration: const InputDecoration(labelText: 'Relationship (e.g. Mother)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    if (name.text.trim().isEmpty || phone.text.replaceAll(RegExp(r'\D'), '').length < 9) {
      if (context.mounted) showSnack(context, 'Enter a name and a valid phone number.', error: true);
      return;
    }
    await DataService.saveContact(uid, id: c?.id, name: name.text, phone: phone.text, relation: relation.text);
  }

  Future<void> _changePassword(BuildContext context) async {
    final current = TextEditingController();
    final next = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Change password'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
          const SizedBox(height: 12),
          TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: 'New password (min 8)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Change')),
        ],
      ),
    );
    if (ok != true) return;
    if (next.text.length < 8) {
      if (context.mounted) showSnack(context, 'New password must be at least 8 characters.', error: true);
      return;
    }
    try {
      await AuthService.changePassword(current.text, next.text);
      if (context.mounted) showSnack(context, 'Password changed.');
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}
