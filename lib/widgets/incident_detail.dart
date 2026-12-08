import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../models/incident.dart';
import '../models/misc_models.dart';
import '../services/data_service.dart';
import '../services/incident_service.dart';
import '../services/location_service.dart';
import '../services/session.dart';
import 'common.dart';

/// Full view of one incident: live map, details, evidence, timeline and –
/// for security officers / admins – the management panel (4.2.7).
class IncidentDetail extends StatelessWidget {
  final String incidentId;
  const IncidentDetail({super.key, required this.incidentId});

  @override
  Widget build(BuildContext context) {
    return StreamView<Incident?>(
      stream: IncidentService.watch(incidentId),
      builder: (context, i) {
        if (i == null) return const EmptyState(Icons.search_off, 'Incident not found.');
        final me = Session.user;
        final canManage = me != null && (me.isSecurity || me.isAdmin);
        final wide = MediaQuery.of(context).size.width > 900;

        final map = i.location == null
            ? const EmptyState(Icons.location_off, 'No location was shared.')
            : ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: PinMap(
                  key: ValueKey('${i.location!.latitude},${i.location!.longitude}'),
                  pins: [MapPin(i.location!, i.reporterName)],
                  zoom: 17,
                ),
              );

        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              if (i.isSos) const Padding(padding: EdgeInsets.only(right: 8), child: SosBadge()),
              Expanded(child: Text(i.category, style: Theme.of(context).textTheme.titleLarge)),
              StatusChip(i.status),
            ]),
            const SizedBox(height: 8),
            if (i.liveTracking)
              Card(
                color: Colors.red.shade50,
                child: ListTile(
                  leading: const Icon(Icons.gps_fixed, color: Colors.red),
                  title: const Text('Live location sharing is ON'),
                  subtitle: Text('Last update: ${timeAgo(i.locationUpdatedAt)}'),
                ),
              ),
            _row('Reported by', '${i.reporterName} (${Roles.label(i.reporterRole)})'),
            _row('Phone', i.reporterPhone.isEmpty ? '—' : i.reporterPhone),
            _row('Reported', fmtDate(i.createdAt)),
            if (i.assignedTeamName != null) _row('Response team', i.assignedTeamName!),
            if (i.resolvedAt != null) _row('Resolved', fmtDate(i.resolvedAt)),
            if (i.locationNote.isNotEmpty) _row('Location note', i.locationNote),
            const SizedBox(height: 8),
            Text(i.description),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (i.location != null && canManage)
                FilledButton.icon(
                  onPressed: () => LocationService.navigateTo(i.location!),
                  icon: const Icon(Icons.directions),
                  label: const Text('Navigate'),
                ),
              if (i.reporterPhone.isNotEmpty && canManage)
                OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('tel:${i.reporterPhone}')),
                  icon: const Icon(Icons.call),
                  label: const Text('Call reporter'),
                ),
              if (i.isSos && i.isOpen && me?.uid == i.reporterId)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: () async {
                    if (await confirm(context, 'Are you safe?', 'This will close your SOS and stop sharing your location.')) {
                      await IncidentService.markSafe(i);
                    }
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text("I'm safe"),
                ),
            ]),
            if (i.mediaUrls.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Evidence', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var k = 0; k < i.mediaUrls.length; k++) _media(context, i.mediaUrls[k], k < i.mediaTypes.length ? i.mediaTypes[k] : 'image'),
              ]),
            ],
            if (canManage && i.isOpen) ...[
              const SizedBox(height: 16),
              _ManagePanel(incident: i),
            ],
            const SizedBox(height: 16),
            Text('Timeline', style: Theme.of(context).textTheme.titleMedium),
            _Timeline(incidentId: i.id),
          ],
        );

        if (wide) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: Padding(padding: const EdgeInsets.all(16), child: map)),
            Expanded(flex: 4, child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: info)),
          ]);
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          SizedBox(height: 260, child: map),
          const SizedBox(height: 16),
          info,
        ]);
      },
    );
  }

  static Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 120, child: Text(k, style: const TextStyle(color: Colors.grey))),
          Expanded(child: Text(v)),
        ]),
      );

  static Widget _media(BuildContext context, String url, String type) {
    if (type == 'video') {
      return OutlinedButton.icon(
        onPressed: url.startsWith('http')
            ? () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
            : () => showSnack(context, 'Video playback is available once Firebase Storage is connected.'),
        icon: const Icon(Icons.play_circle),
        label: const Text('Play video'),
      );
    }
    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        builder: (_) => Dialog(child: InteractiveViewer(child: evidenceImage(url))),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: evidenceImage(url, width: 110, height: 110, fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox(width: 110, height: 110, child: Icon(Icons.broken_image))),
      ),
    );
  }
}

class _ManagePanel extends StatefulWidget {
  final Incident incident;
  const _ManagePanel({required this.incident});
  @override
  State<_ManagePanel> createState() => _ManagePanelState();
}

class _ManagePanelState extends State<_ManagePanel> {
  late String _status = widget.incident.status;
  String? _teamId;
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _teamId = widget.incident.assignedTeamId;
  }

  // Keep the form in step with the live incident (e.g. after saving, or when
  // another officer updates it), so a later save never reverts the status.
  @override
  void didUpdateWidget(covariant _ManagePanel old) {
    super.didUpdateWidget(old);
    if (old.incident.status != widget.incident.status) _status = widget.incident.status;
    if (old.incident.assignedTeamId != widget.incident.assignedTeamId) _teamId = widget.incident.assignedTeamId;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(List<Team> teams) async {
    final team = teams.where((t) => t.id == _teamId).firstOrNull;
    final teamChanged = team != null && team.id != widget.incident.assignedTeamId;
    var status = _status;
    if (teamChanged && status == IncidentStatus.pending) status = IncidentStatus.assigned;
    if (status == widget.incident.status && !teamChanged && _note.text.trim().isEmpty) {
      showSnack(context, 'Nothing to update.');
      return;
    }
    setState(() => _busy = true);
    try {
      await IncidentService.updateStatus(widget.incident, status, _note.text, team: teamChanged ? team : null);
      _note.clear();
      if (mounted) showSnack(context, 'Incident updated. The reporter has been notified.');
    } catch (e) {
      if (mounted) showSnack(context, 'Update failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: StreamView<List<Team>>(
          stream: DataService.teams(),
          builder: (context, teams) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Manage incident', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('status-$_status'),
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: [for (final s in IncidentStatus.all) DropdownMenuItem(value: s, child: Text(IncidentStatus.label(s)))],
              onChanged: (v) => setState(() => _status = v!),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('team-$_teamId'),
              initialValue: teams.any((t) => t.id == _teamId) ? _teamId : null,
              decoration: const InputDecoration(labelText: 'Assign to response team'),
              items: [for (final t in teams) DropdownMenuItem(value: t.id, child: Text(t.name))],
              onChanged: (v) => setState(() => _teamId = v),
              hint: Text(teams.isEmpty ? 'No teams yet (create in admin dashboard)' : 'Choose team'),
            ),
            const SizedBox(height: 12),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'Progress note (optional)'), maxLines: 2),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : () => _save(teams),
              icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
              label: const Text('Save update'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  final String incidentId;
  const _Timeline({required this.incidentId});

  @override
  Widget build(BuildContext context) => StreamView<List<IncidentUpdate>>(
        stream: IncidentService.updates(incidentId),
        builder: (context, list) => Column(children: [
          for (final u in list)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.circle, size: 14, color: IncidentStatus.color(u.status)),
              title: Text(u.note),
              subtitle: Text('${IncidentStatus.label(u.status)} · ${u.byName.isEmpty ? 'System' : u.byName} · ${fmtDate(u.at)}'),
            ),
        ]),
      );
}
