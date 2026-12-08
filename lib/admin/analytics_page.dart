import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/constants.dart';
import '../models/incident.dart';
import '../services/audit_service.dart';
import '../services/incident_service.dart';
import '../services/session.dart';
import '../widgets/common.dart';

/// Reports and analytics (requirement 4.2.10): trends, categories,
/// status, heatmap of high-risk areas, and PDF export.
class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});
  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

// Chart colours (validated default palette, light mode).
const _series1 = Color(0xFF257DE0); // single-series bars
const _ink = Color(0xFF191919);
const _ink2 = Color(0xFF666666);
const _grid = Color(0xFFE6E6E6);
// Sequential single-hue ramp (light → dark) for heatmap density.
const _heat = [Color(0xFFFCBBA1), Color(0xFFFC9272), Color(0xFFFB6A4A), Color(0xFFDE2D26), Color(0xFFA50F15)];

class _AnalyticsPageState extends State<AnalyticsPage> {
  late final Stream<List<Incident>> _stream = IncidentService.all(limit: 5000);
  int _days = 30;
  bool _exporting = false;

  List<Incident> _inRange(List<Incident> all) {
    final from = DateTime.now().subtract(Duration(days: _days));
    return all.where((i) => i.createdAt != null && i.createdAt!.isAfter(from)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return StreamView<List<Incident>>(
      stream: _stream,
      builder: (context, all) {
        final list = _inRange(all);
        final byCategory = <String, int>{};
        final byStatus = {for (final s in IncidentStatus.all) s: 0};
        for (final i in list) {
          byCategory[i.category] = (byCategory[i.category] ?? 0) + 1;
          byStatus[i.status] = (byStatus[i.status] ?? 0) + 1;
        }
        final catSorted = byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final hotspots = _hotspots(list);

        return ListView(padding: const EdgeInsets.all(24), children: [
          // Filters in one row above the charts.
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 7, label: Text('7 days')),
                ButtonSegment(value: 30, label: Text('30 days')),
                ButtonSegment(value: 90, label: Text('90 days')),
                ButtonSegment(value: 365, label: Text('1 year')),
              ],
              selected: {_days},
              onSelectionChanged: (s) => setState(() => _days = s.first),
            ),
            Text('${list.length} incidents · ${list.where((i) => i.isSos).length} SOS', style: const TextStyle(color: _ink2)),
            FilledButton.icon(
              onPressed: _exporting ? null : () => _exportPdf(list, catSorted, byStatus, hotspots),
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(_exporting ? 'Preparing…' : 'Export PDF report'),
            ),
          ]),
          const SizedBox(height: 16),
          _card('Incidents per day', 'Last $_days days', SizedBox(height: 260, child: _TrendChart(list: list, days: _days))),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, c) {
            final cat = _card('By category', 'Number of incidents', _Bars(entries: [for (final e in catSorted) _BarEntry(e.key, e.value, _series1)]));
            final st = _card(
              'By status',
              'Current state of incidents in range',
              _Bars(entries: [for (final s in IncidentStatus.all) _BarEntry(IncidentStatus.label(s), byStatus[s] ?? 0, IncidentStatus.color(s))]),
            );
            if (c.maxWidth > 900) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: cat), const SizedBox(width: 16), Expanded(child: st)]);
            }
            return Column(children: [cat, const SizedBox(height: 16), st]);
          }),
          const SizedBox(height: 16),
          _card(
            'Heatmap – high-risk areas',
            'Incidents grouped into ~100 m areas. Darker = more incidents.',
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: 460, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _Heatmap(spots: hotspots))),
              const SizedBox(height: 8),
              _HeatLegend(max: hotspots.isEmpty ? 0 : hotspots.first.count),
              const SizedBox(height: 12),
              const Text('Top hotspots', style: TextStyle(fontWeight: FontWeight.bold)),
              if (hotspots.isEmpty) const Text('No incidents with GPS location in this period.', style: TextStyle(color: _ink2)),
              for (final h in hotspots.take(5))
                ListTile(
                  dense: true,
                  leading: CircleAvatar(radius: 12, backgroundColor: _heatColor(h.count, hotspots.first.count)),
                  title: Text('${h.count} incident${h.count == 1 ? '' : 's'} · mostly ${h.topCategory}'),
                  subtitle: Text('${h.center.latitude.toStringAsFixed(5)}, ${h.center.longitude.toStringAsFixed(5)}'
                      '${h.placeNote.isEmpty ? '' : ' · "${h.placeNote}"'}'),
                ),
            ]),
          ),
        ]);
      },
    );
  }

  Widget _card(String title, String subtitle, Widget child) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _ink)),
            Text(subtitle, style: const TextStyle(color: _ink2)),
            const SizedBox(height: 16),
            child,
          ]),
        ),
      );

  // ------------------------------------------------------------ PDF export
  Future<void> _exportPdf(List<Incident> list, List<MapEntry<String, int>> cats, Map<String, int> byStatus, List<_Hotspot> hot) async {
    setState(() => _exporting = true);
    try {
      final df = DateFormat('d MMM yyyy HH:mm');
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text('Valley View University – Campus Safety Report', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.Text('Period: last $_days days · Generated ${df.format(DateTime.now())} by ${Session.user?.name ?? ''}'),
          pw.SizedBox(height: 12),
          pw.Text('Summary', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Bullet(text: 'Total incidents: ${list.length}'),
          pw.Bullet(text: 'SOS alerts: ${list.where((i) => i.isSos).length}'),
          for (final s in IncidentStatus.all) pw.Bullet(text: '${IncidentStatus.label(s)}: ${byStatus[s] ?? 0}'),
          pw.SizedBox(height: 12),
          pw.Text('Incidents by category', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.TableHelper.fromTextArray(headers: ['Category', 'Count'], data: [for (final c in cats) [c.key, '${c.value}']]),
          pw.SizedBox(height: 12),
          pw.Text('Hotspots (high-risk areas)', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.TableHelper.fromTextArray(
            headers: ['Incidents', 'Main category', 'Coordinates', 'Place note'],
            data: [
              for (final h in hot.take(10))
                ['${h.count}', h.topCategory, '${h.center.latitude.toStringAsFixed(5)}, ${h.center.longitude.toStringAsFixed(5)}', h.placeNote],
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text('All incidents', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.TableHelper.fromTextArray(
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            headers: ['Date', 'Type', 'Category', 'Reporter', 'Place', 'Team', 'Status'],
            data: [
              for (final i in list)
                [
                  i.createdAt == null ? '' : df.format(i.createdAt!),
                  i.isSos ? 'SOS' : 'Report',
                  i.category,
                  i.reporterName,
                  i.locationNote,
                  i.assignedTeamName ?? '',
                  IncidentStatus.label(i.status),
                ],
            ],
          ),
        ],
      ));
      final bytes = await doc.save();
      await Printing.sharePdf(bytes: bytes, filename: 'vvu-safety-report-${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf');
      await AuditService.log('report_export', 'Exported PDF report (last $_days days)');
    } catch (e) {
      if (mounted) showSnack(context, 'Export failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

// ------------------------------------------------------------ Trend chart
class _TrendChart extends StatelessWidget {
  final List<Incident> list;
  final int days;
  const _TrendChart({required this.list, required this.days});

  @override
  Widget build(BuildContext context) {
    // Group by day (≤ 90 days) or by week (1 year) to keep bars readable.
    final byWeek = days > 90;
    final buckets = byWeek ? (days / 7).ceil() : days;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: (byWeek ? buckets * 7 : buckets) - 1));
    final counts = List<int>.filled(buckets, 0);
    for (final i in list) {
      final d = i.createdAt!.difference(start).inDays;
      final b = byWeek ? d ~/ 7 : d;
      if (b >= 0 && b < buckets) counts[b]++;
    }
    // A "nice" top value that is a whole multiple of the grid step, so the
    // axis never repeats a label.
    final peak = math.max(4, counts.fold<int>(0, math.max));
    final step = math.max(1, (peak / 4).ceil());
    final maxY = (step * ((peak / step).ceil() + 1)).toDouble();
    final labelEvery = math.max(1, (buckets / 8).ceil());
    final df = DateFormat('d MMM');
    DateTime bucketDate(int b) => start.add(Duration(days: byWeek ? b * 7 : b));

    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceBetween,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step.toDouble(),
          getDrawingHorizontalLine: (_) => const FlLine(color: _grid, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: true, border: const Border(bottom: BorderSide(color: _ink2))),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: step.toDouble(),
              getTitlesWidget: (v, _) => Text(v.toInt().toString(), style: const TextStyle(color: _ink2, fontSize: 11)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (v, _) {
                final b = v.toInt();
                if (b % labelEvery != 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(df.format(bucketDate(b)), style: const TextStyle(color: _ink2, fontSize: 11)),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => _ink,
            getTooltipItem: (group, _, rod, _) => BarTooltipItem(
              '${byWeek ? 'Week of ' : ''}${df.format(bucketDate(group.x))}\n${rod.toY.toInt()} incident${rod.toY == 1 ? '' : 's'}',
              const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
        barGroups: [
          for (var b = 0; b < buckets; b++)
            BarChartGroupData(x: b, barRods: [
              BarChartRodData(
                toY: counts[b].toDouble(),
                color: _series1,
                width: math.max(3, math.min(18, 600 / buckets)),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ]),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Horizontal bars (also the table view)
class _BarEntry {
  final String label;
  final int value;
  final Color color;
  const _BarEntry(this.label, this.value, this.color);
}

class _Bars extends StatelessWidget {
  final List<_BarEntry> entries;
  const _Bars({required this.entries});

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('No data in this period.', style: TextStyle(color: _ink2)));
    final max = entries.map((e) => e.value).fold<int>(1, math.max);
    return Column(children: [
      for (final e in entries)
        Tooltip(
          message: '${e.label}: ${e.value}',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(width: 150, child: Text(e.label, style: const TextStyle(color: _ink), overflow: TextOverflow.ellipsis)),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: 18,
                      width: math.max(2, c.maxWidth * e.value / max),
                      decoration: BoxDecoration(color: e.color, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4))),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 40, child: Text('${e.value}', textAlign: TextAlign.right, style: const TextStyle(color: _ink, fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------ Heatmap
class _Hotspot {
  final LatLng center;
  final int count;
  final String topCategory;
  final String placeNote;
  const _Hotspot(this.center, this.count, this.topCategory, this.placeNote);
}

/// Groups incidents into grid cells of ~60 m and returns them, busiest first.
List<_Hotspot> _hotspots(List<Incident> list) {
  const cell = 0.0009; // degrees ≈ 100 m
  final groups = <String, List<Incident>>{};
  for (final i in list.where((i) => i.location != null)) {
    final key = '${(i.location!.latitude / cell).floor()}_${(i.location!.longitude / cell).floor()}';
    groups.putIfAbsent(key, () => []).add(i);
  }
  final spots = groups.values.map((g) {
    final lat = g.map((i) => i.location!.latitude).reduce((a, b) => a + b) / g.length;
    final lng = g.map((i) => i.location!.longitude).reduce((a, b) => a + b) / g.length;
    final cats = <String, int>{};
    for (final i in g) {
      cats[i.category] = (cats[i.category] ?? 0) + 1;
    }
    final top = (cats.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    final note = g.map((i) => i.locationNote).firstWhere((n) => n.isNotEmpty, orElse: () => '');
    return _Hotspot(LatLng(lat, lng), g.length, top, note);
  }).toList()
    ..sort((a, b) => b.count.compareTo(a.count));
  return spots;
}

Color _heatColor(int count, int max) {
  if (max <= 1) return _heat[2];
  final t = (count - 1) / (max - 1);
  return _heat[(t * (_heat.length - 1)).round().clamp(0, _heat.length - 1)];
}

class _Heatmap extends StatelessWidget {
  final List<_Hotspot> spots;
  const _Heatmap({required this.spots});

  @override
  Widget build(BuildContext context) {
    final max = spots.isEmpty ? 1 : spots.first.count;
    return FlutterMap(
      options: const MapOptions(initialCenter: kCampusCenter, initialZoom: 16, interactionOptions: mapInteraction),
      children: [
        osmTiles(),
        CircleLayer(circles: [
          // Draw light (small counts) first so dense spots sit on top.
          for (final s in spots.reversed)
            CircleMarker(
              point: s.center,
              radius: 25 + 20 * (s.count / max),
              useRadiusInMeter: true,
              color: _heatColor(s.count, max).withValues(alpha: 0.7),
              borderColor: Colors.white,
              borderStrokeWidth: 2,
            ),
        ]),
        MarkerLayer(markers: [
          for (final s in spots)
            Marker(
              point: s.center,
              width: 36,
              height: 36,
              child: Tooltip(
                message: '${s.count} incident${s.count == 1 ? '' : 's'} · mostly ${s.topCategory}',
                child: Center(
                  child: Text('${s.count}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, shadows: [Shadow(blurRadius: 3)])),
                ),
              ),
            ),
        ]),
        const MapZoomButtons(),
        const SimpleAttributionWidget(source: Text('OpenStreetMap')),
      ],
    );
  }
}

class _HeatLegend extends StatelessWidget {
  final int max;
  const _HeatLegend({required this.max});

  @override
  Widget build(BuildContext context) => Row(children: [
        const Text('Fewer', style: TextStyle(color: _ink2, fontSize: 12)),
        const SizedBox(width: 8),
        for (final c in _heat) Container(width: 28, height: 12, margin: const EdgeInsets.only(right: 2), color: c),
        const SizedBox(width: 8),
        Text('More${max > 0 ? ' (max $max per area)' : ''}', style: const TextStyle(color: _ink2, fontSize: 12)),
      ]);
}
