import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import '../models/incident.dart';
import '../services/data_service.dart';
import '../services/incident_service.dart';
import '../services/location_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';
import 'sos_active_screen.dart';

/// Home screen with the one-touch SOS button (requirement 4.2.2).
class HomeSosScreen extends StatefulWidget {
  final VoidCallback onReport;
  const HomeSosScreen({super.key, required this.onReport});
  @override
  State<HomeSosScreen> createState() => _HomeSosScreenState();
}

class _HomeSosScreenState extends State<HomeSosScreen> {
  bool _sending = false;

  Future<void> _sendSos() async {
    final user = Session.user;
    if (user == null || _sending) return;
    setState(() => _sending = true);
    try {
      final where = await LocationService.current();
      final id = await IncidentService.createSos(user, where);
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => SosActiveScreen(incidentId: id, notifyContacts: true)));
    } catch (e) {
      if (mounted) showSnack(context, 'Could not send SOS: $e', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _callSecurity() async {
    final s = await DataService.settingsOnce();
    await launchUrl(Uri.parse('tel:${s.securityPhone}'));
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.user!;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Hello, ${user.name.split(' ').first}', style: Theme.of(context).textTheme.headlineSmall),
        const Text('In danger? Press and hold the button for 1 second.', style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 24),
        // Show a banner if this user already has an active SOS.
        StreamBuilder<List<Incident>>(
          stream: IncidentService.mine(user.uid),
          builder: (context, s) {
            final active = (s.data ?? []).where((i) => i.isSos && i.isOpen).firstOrNull;
            if (active == null) return const SizedBox.shrink();
            return Card(
              color: Colors.red.shade50,
              child: ListTile(
                leading: const Icon(Icons.warning, color: kDanger),
                title: const Text('Your SOS is active'),
                subtitle: const Text('Tap to keep sharing your live location'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SosActiveScreen(incidentId: active.id))),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Center(
          child: GestureDetector(
            onLongPress: _sendSos,
            onTap: () => showSnack(context, 'Press and HOLD to send SOS (prevents accidental alerts).'),
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kDanger,
                boxShadow: [BoxShadow(color: kDanger.withValues(alpha: 0.4), blurRadius: 40, spreadRadius: 8)],
              ),
              alignment: Alignment.center,
              child: _sending
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('SOS', style: TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w900)),
                      Text('HOLD TO SEND', style: TextStyle(color: Colors.white70, letterSpacing: 2)),
                    ]),
            ),
          ),
        ),
        const SizedBox(height: 32),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(onPressed: _callSecurity, icon: const Icon(Icons.call), label: const Text('Call security')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(onPressed: widget.onReport, icon: const Icon(Icons.report), label: const Text('Report incident')),
          ),
        ]),
        const SizedBox(height: 24),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'When you send an SOS:\n'
              '• Campus security is alerted instantly\n'
              '• Your live GPS location is shared until you are safe\n'
              '• You can text your emergency contacts with your location',
            ),
          ),
        ),
      ],
    );
  }
}
