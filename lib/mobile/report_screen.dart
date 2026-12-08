import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../core/constants.dart';
import '../services/incident_service.dart';
import '../services/location_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';

/// Incident reporting with photo/video evidence and location
/// (requirement 4.2.3, flowchart Figure 4.1).
class ReportScreen extends StatefulWidget {
  final VoidCallback? onSubmitted;
  const ReportScreen({super.key, this.onSubmitted});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _maxFiles = 4;
  static const _maxBytes = 25 * 1024 * 1024; // 25 MB per file

  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _locationNote = TextEditingController();
  final _picker = ImagePicker();
  String? _category;
  final List<XFile> _media = [];
  final Map<XFile, Uint8List?> _thumbs = {};
  LatLng? _location;
  bool _locating = false;
  bool _sending = false;

  @override
  void dispose() {
    _description.dispose();
    _locationNote.dispose();
    super.dispose();
  }

  Future<void> _addMedia(ImageSource src, {bool video = false}) async {
    if (_media.length >= _maxFiles) {
      showSnack(context, 'You can attach up to $_maxFiles files.');
      return;
    }
    try {
      final f = video
          ? await _picker.pickVideo(source: src, maxDuration: const Duration(seconds: 60))
          : await _picker.pickImage(source: src, imageQuality: 70, maxWidth: 1920);
      if (f == null) return;
      // Validate image / video (Figure 4.1: "Validate image or video").
      final size = await f.length();
      if (size > _maxBytes) {
        if (mounted) showSnack(context, 'File is too large (max 25 MB).', error: true);
        return;
      }
      final thumb = video ? null : await f.readAsBytes();
      setState(() {
        _media.add(f);
        _thumbs[f] = thumb;
      });
    } catch (e) {
      if (mounted) showSnack(context, 'Could not attach file: $e', error: true);
    }
  }

  Future<void> _getLocation() async {
    setState(() => _locating = true);
    try {
      final p = await LocationService.current();
      setState(() => _location = p);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_location == null && _locationNote.text.trim().isEmpty) {
      showSnack(context, 'Share your GPS location or describe where it happened.', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      await IncidentService.createReport(
        user: Session.user!,
        category: _category!,
        description: _description.text,
        media: _media,
        location: _location,
        locationNote: _locationNote.text,
      );
      if (!mounted) return;
      showSnack(context, 'Report sent. Campus security has been notified.');
      _form.currentState!.reset();
      _description.clear();
      _locationNote.clear();
      setState(() {
        _category = null;
        _media.clear();
        _thumbs.clear();
        _location = null;
      });
      widget.onSubmitted?.call();
    } catch (e) {
      if (mounted) showSnack(context, 'Could not send report: $e', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'What happened?', prefixIcon: Icon(Icons.category)),
          items: [for (final c in IncidentCategory.all) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (v) => setState(() => _category = v),
          validator: (v) => v == null ? 'Choose a category' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _description,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(labelText: 'Describe the incident', alignLabelWithHint: true),
          validator: (v) => (v == null || v.trim().length < 10) ? 'Please give a bit more detail (at least 10 characters)' : null,
        ),
        const SizedBox(height: 8),
        Text('Evidence (optional)', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in _media)
            Stack(children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: Colors.grey.shade200),
                clipBehavior: Clip.antiAlias,
                child: _thumbs[f] != null ? Image.memory(_thumbs[f]!, fit: BoxFit.cover) : const Icon(Icons.videocam, size: 40),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: InkWell(
                  onTap: () => setState(() {
                    _media.remove(f);
                    _thumbs.remove(f);
                  }),
                  child: const CircleAvatar(radius: 12, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
                ),
              ),
            ]),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: () => _addMedia(ImageSource.camera), icon: const Icon(Icons.photo_camera), label: const Text('Photo')),
          OutlinedButton.icon(onPressed: () => _addMedia(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text('Gallery')),
          OutlinedButton.icon(onPressed: () => _addMedia(ImageSource.camera, video: true), icon: const Icon(Icons.videocam), label: const Text('Video')),
        ]),
        const SizedBox(height: 16),
        Text('Location', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (_location != null)
          SizedBox(
            height: 180,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: PinMap(key: ValueKey(_location), pins: [MapPin(_location!, 'Incident location')], zoom: 17),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _locating ? null : _getLocation,
          icon: _locating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location),
          label: Text(_location == null ? 'Use my current location' : 'Location confirmed – refresh'),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _locationNote,
          decoration: const InputDecoration(labelText: 'Place description (e.g. "Behind the library")'),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _sending ? null : _submit,
          icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
          label: Text(_sending ? 'Sending…' : 'Send report to security'),
        ),
      ]),
    );
  }
}
