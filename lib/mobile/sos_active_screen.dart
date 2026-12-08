import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/incident.dart';
import '../services/data_service.dart';
import '../services/incident_service.dart';
import '../services/location_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';

/// Shown while an SOS is active: streams the user's GPS position to Firestore
/// until security resolves it or the user marks themselves safe (4.2.4).
class SosActiveScreen extends StatefulWidget {
  final String incidentId;
  final bool notifyContacts;
  const SosActiveScreen({super.key, required this.incidentId, this.notifyContacts = false});

  @override
  State<SosActiveScreen> createState() => _SosActiveScreenState();
}

class _SosActiveScreenState extends State<SosActiveScreen> {
  StreamSubscription<LatLng>? _gps;
  StreamSubscription<Incident?>? _watch;
  Incident? _incident;
  LatLng? _last;
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
  int _intervalSeconds = 10;

  @override
  void initState() {
    super.initState();
    _start();
    if (widget.notifyContacts) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _textContacts(auto: true));
    }
  }

  Future<void> _start() async {
    _intervalSeconds = (await DataService.settingsOnce()).locationIntervalSeconds;
    _watch = IncidentService.watch(widget.incidentId).listen((i) {
      if (!mounted) return;
      setState(() => _incident = i);
      if (i == null || !i.isOpen || !i.liveTracking) _stopGps();
    });
    try {
      await LocationService.ensurePermission();
      _gps = LocationService.track().listen((p) {
        _last = p;
        if (DateTime.now().difference(_lastSent).inSeconds >= _intervalSeconds) {
          _lastSent = DateTime.now();
          IncidentService.updateLiveLocation(widget.incidentId, p);
        }
        if (mounted) setState(() {});
      });
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  void _stopGps() {
    _gps?.cancel();
    _gps = null;
  }

  @override
  void dispose() {
    _stopGps();
    _watch?.cancel();
    super.dispose();
  }

  Future<void> _textContacts({bool auto = false}) async {
    final user = Session.user;
    if (user == null) return;
    final contacts = await DataService.contactsOnce(user.uid);
    if (contacts.isEmpty) {
      if (mounted && !auto) showSnack(context, 'You have no emergency contacts yet. Add them in Profile.');
      return;
    }
    final settings = await DataService.settingsOnce();
    final where = _last ?? _incident?.location;
    final msg = '${settings.sosMessage} ${where == null ? '' : LocationService.mapsLink(where)} – ${user.name}, VVU';
    final numbers = contacts.map((c) => c.phone).join(',');
    final uri = Uri(scheme: 'sms', path: numbers, queryParameters: {'body': msg});
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final i = _incident;
    final open = i?.isOpen ?? true;
    final where = _last ?? i?.location;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: open ? kDanger : Colors.green,
        title: Text(open ? 'SOS ACTIVE' : 'SOS closed'),
      ),
      body: Column(children: [
        Container(
          width: double.infinity,
          color: open ? Colors.red.shade50 : Colors.green.shade50,
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(open ? 'Security has been alerted' : 'This emergency is resolved',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              if (i != null) StatusChip(i.status),
            ]),
            const SizedBox(height: 4),
            if (open)
              Text(_gps != null
                  ? 'Sharing your live location every $_intervalSeconds s. Keep this screen open.'
                  : 'Waiting for GPS…'),
            if (i?.assignedTeamName != null) Text('Responding team: ${i!.assignedTeamName}'),
          ]),
        ),
        Expanded(
          child: where == null
              ? const Center(child: CircularProgressIndicator())
              : PinMap(key: ValueKey('${where.latitude}${where.longitude}'), pins: [MapPin(where, 'You')], zoom: 17),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async => launchUrl(Uri.parse('tel:${(await DataService.settingsOnce()).securityPhone}')),
                    icon: const Icon(Icons.call),
                    label: const Text('Call security'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _textContacts(),
                    icon: const Icon(Icons.sms),
                    label: const Text('Text contacts'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              if (open && i != null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: () async {
                      if (await confirm(context, 'Are you safe?', 'This closes your SOS and stops location sharing.')) {
                        await IncidentService.markSafe(i);
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.check_circle),
                    label: const Text("I'm safe now"),
                  ),
                ),
              if (!open)
                SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))),
              if (i != null && i.status != IncidentStatus.pending && open)
                const Padding(padding: EdgeInsets.only(top: 8), child: Text('Help is on the way.', style: TextStyle(fontWeight: FontWeight.bold))),
            ]),
          ),
        ),
      ]),
    );
  }
}
