import 'package:flutter/material.dart';

import '../models/misc_models.dart';
import '../services/notification_service.dart';
import '../widgets/common.dart';

/// Campus emergency announcements to every user (requirement 4.2.6).
class AnnouncementsPage extends StatefulWidget {
  const AnnouncementsPage({super.key});
  @override
  State<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends State<AnnouncementsPage> {
  late final Stream<List<AppNotification>> _stream = NotificationService.announcements();
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      showSnack(context, 'Enter a title and a message.', error: true);
      return;
    }
    if (!await confirm(context, 'Send to everyone?', 'All students, staff and officers will receive this announcement.', ok: 'Send')) return;
    setState(() => _busy = true);
    try {
      await NotificationService.announce(_title.text.trim(), _body.text.trim());
      _title.clear();
      _body.clear();
      if (mounted) showSnack(context, 'Announcement sent.');
    } catch (e) {
      if (mounted) showSnack(context, 'Failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(24), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('New announcement', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title (e.g. Fire drill at 2 pm)')),
            const SizedBox(height: 12),
            TextField(controller: _body, maxLines: 4, decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true)),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(onPressed: _busy ? null : _send, icon: const Icon(Icons.campaign), label: const Text('Send to everyone')),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      const Text('Sent announcements', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      StreamView<List<AppNotification>>(
        stream: _stream,
        builder: (context, list) => Column(children: [
          if (list.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('None yet.')),
          for (final n in list)
            Card(child: ListTile(leading: const Icon(Icons.campaign, color: Colors.orange), title: Text(n.title), subtitle: Text('${n.body}\n${fmtDate(n.createdAt)}'))),
        ]),
      ),
    ]);
  }
}
