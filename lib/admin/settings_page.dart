import 'package:flutter/material.dart';

import '../models/misc_models.dart';
import '../services/data_service.dart';
import '../widgets/common.dart';

/// System configuration (requirement 4.2.12).
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _phone = TextEditingController();
  final _sos = TextEditingController();
  int _interval = 10;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    DataService.settingsOnce().then((s) {
      if (!mounted) return;
      setState(() {
        _phone.text = s.securityPhone;
        _sos.text = s.sosMessage;
        _interval = s.locationIntervalSeconds;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    _sos.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await DataService.saveSettings(AppSettings(securityPhone: _phone.text.trim(), sosMessage: _sos.text.trim(), locationIntervalSeconds: _interval));
      if (mounted) showSnack(context, 'Settings saved.');
    } catch (e) {
      if (mounted) showSnack(context, 'Failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(24), children: [
      Align(alignment: Alignment.centerLeft, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _phone,
                decoration: const InputDecoration(labelText: 'Campus security phone number', helperText: 'Used by the "Call security" buttons in the app'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _sos,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'SOS text message to emergency contacts', helperText: 'A Google Maps link to the user\'s location is added automatically'),
              ),
              const SizedBox(height: 16),
              Text('Live location update interval: $_interval seconds'),
              Slider(value: _interval.toDouble(), min: 5, max: 60, divisions: 11, label: '$_interval s', onChanged: (v) => setState(() => _interval = v.round())),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: FilledButton(onPressed: _busy ? null : _save, child: const Text('Save settings'))),
            ]),
          ),
        ),
      )),
      const SizedBox(height: 16),
      Align(alignment: Alignment.centerLeft, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: const Card(
          child: ListTile(
            leading: Icon(Icons.backup),
            title: Text('Data backup'),
            subtitle: Text('Data is stored in Cloud Firestore, which is replicated automatically by Google. '
                'Daily backups are switched on in the Firebase console (see SETUP.md, step 8).'),
          ),
        ),
      )),
    ]);
  }
}
