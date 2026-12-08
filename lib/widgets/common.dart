import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../core/constants.dart';

final _dt = DateFormat('d MMM yyyy, h:mm a');
String fmtDate(DateTime? d) => d == null ? '—' : _dt.format(d);

String timeAgo(DateTime? d) {
  if (d == null) return 'just now';
  final diff = DateTime.now().difference(d);
  if (diff.inSeconds < 60) return '${diff.inSeconds.clamp(0, 59)}s ago';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return '${diff.inDays} d ago';
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? Theme.of(context).colorScheme.error : null,
  ));
}

Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'Yes'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = IncidentStatus.color(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20), border: Border.all(color: c)),
      child: Text(IncidentStatus.label(status), style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}

class SosBadge extends StatelessWidget {
  const SosBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: const Color(0xFFD32F2F), borderRadius: BorderRadius.circular(6)),
        child: const Text('SOS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
      );
}

/// OpenStreetMap tiles – free, no API key needed.
TileLayer osmTiles() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'edu.vvu.vvu_campus_safety',
    );

/// A map with one or more pins.
class PinMap extends StatelessWidget {
  final List<MapPin> pins;
  final LatLng? center;
  final double zoom;
  final MapController? controller;

  const PinMap({super.key, required this.pins, this.center, this.zoom = 16, this.controller});

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center ?? (pins.isNotEmpty ? pins.first.point : kCampusCenter),
        initialZoom: zoom,
        interactionOptions: mapInteraction,
      ),
      children: [
        osmTiles(),
        MarkerLayer(
          markers: [
            for (final p in pins)
              Marker(
                point: p.point,
                width: 44,
                height: 44,
                child: GestureDetector(
                  onTap: p.onTap,
                  child: Tooltip(message: p.label, child: Icon(Icons.location_pin, color: p.color, size: 44)),
                ),
              ),
          ],
        ),
        const MapZoomButtons(),
        const SimpleAttributionWidget(source: Text('OpenStreetMap')),
      ],
    );
  }
}

/// Drag, pinch and double-click zoom, but no mouse-wheel zoom: maps sit inside
/// scrolling pages, and the wheel should scroll the page.
const mapInteraction = InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.scrollWheelZoom);

/// Small + / – buttons in the corner of a map.
class MapZoomButtons extends StatelessWidget {
  const MapZoomButtons({super.key});

  
  Widget build(BuildContext context) {
    final controller = MapController.of(context);
    final camera = MapCamera.of(context);
    Widget btn(IconData icon, double delta, String tip) => Material(
          color: Colors.white,
          elevation: 2,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: tip,
            iconSize: 20,
            icon: Icon(icon),
            onPressed: () => controller.move(camera.center, (camera.zoom + delta).clamp(3, 19).toDouble()),
          ),
        );
    return Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          btn(Icons.add, 1, 'Zoom in'),
          const SizedBox(height: 6),
          btn(Icons.remove, -1, 'Zoom out'),
        ]),
      ),
    );
  }
}

class MapPin {
  final LatLng point;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  const MapPin(this.point, this.label, {this.color = const Color(0xFFD32F2F), this.onTap});
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
          ]),
        ),
      );
}

/// Shows a spinner / error / data for a stream.
class StreamView<T> extends StatelessWidget {
  final Stream<T> stream;
  final Widget Function(BuildContext, T) builder;
  const StreamView({super.key, required this.stream, required this.builder});

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
        stream: stream,
        builder: (c, s) {
          if (s.hasError) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Error: ${s.error}', textAlign: TextAlign.center)));
          }
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          return builder(c, s.data as T);
        },
      );
}

/// Shows an evidence photo from a web URL or (in demo mode) an embedded data URL.
Widget evidenceImage(String url, {double? width, double? height, BoxFit? fit, ImageErrorWidgetBuilder? errorBuilder}) {
  if (url.startsWith('data:')) {
    final comma = url.indexOf(',');
    return Image.memory(base64Decode(url.substring(comma + 1)), width: width, height: height, fit: fit, errorBuilder: errorBuilder);
  }
  return Image.network(url, width: width, height: height, fit: fit, errorBuilder: errorBuilder);
}
