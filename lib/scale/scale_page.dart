// The Scale tab: listen to the WH-C06 hanging scale's broadcasts, draw the
// readings live, and average them.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:timer_guy/scale/scale_chart.dart';
import 'package:timer_guy/scale/scale_reading.dart';
import 'package:timer_guy/scale/scale_scanner.dart';
import 'package:timer_guy/theme/theme.dart';

class ScalePage extends StatefulWidget {
  const ScalePage({super.key});

  @override
  State<ScalePage> createState() => _ScalePageState();
}

class _ScalePageState extends State<ScalePage> {
  final ScaleScanner _scanner = ScaleScanner();

  @override
  void initState() {
    super.initState();
    _scanner.addListener(_onScannerChanged);
  }

  void _onScannerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _scanner.removeListener(_onScannerChanged);
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_scanner.isRunning) {
      await _scanner.stop();
    } else {
      await _scanner.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _scanner.stats;
    final steadyKg = _scanner.steadyKg ?? _scanner.latestKg;
    final steadyLb = steadyKg == null ? null : steadyKg * lbPerKg;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          _ReadingCard(kg: steadyKg, lb: steadyLb),
          _StatusLine(scanner: _scanner),
          FButton(
            onPress: _toggle,
            prefix: Icon(_scanner.isRunning ? FIcons.square : FIcons.play),
            child: Text(_scanner.isRunning ? 'Stop' : 'Start'),
          ),
          _ChartCard(scanner: _scanner, stats: stats),
          _StatsGrid(scanner: _scanner, stats: stats),
          if (kIsWeb) const _WebNote(),
          const _HelpText(),
        ],
      ),
    );
  }
}

class _ReadingCard extends StatelessWidget {
  const _ReadingCard({required this.kg, required this.lb});

  final double? kg;
  final double? lb;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.45),
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            'on the scale',
            style: typography.sm.copyWith(color: colors.mutedForeground),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 8,
            children: [
              Text(
                kg == null ? '--.--' : kg!.toStringAsFixed(2),
                style: typography.xl5Semibold,
              ),
              Text(
                'kg',
                style: typography.lg.copyWith(color: colors.mutedForeground),
              ),
            ],
          ),
          Text(
            lb == null ? '-- lb' : '${lb!.toStringAsFixed(1)} lb',
            style: typography.lg.copyWith(color: colors.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.scanner});

  final ScaleScanner scanner;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final status = scanner.status;
    final color = switch (status) {
      ScaleStatus.live => colors.accent,
      ScaleStatus.error || ScaleStatus.wrongUnit => colors.error,
      _ => colors.mutedForeground,
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        Expanded(
          child: Text(
            _statusText(status),
            style: context.theme.typography.sm.copyWith(color: color),
          ),
        ),
      ],
    );
  }

  String _statusText(ScaleStatus status) {
    switch (status) {
      case ScaleStatus.idle:
        return scanner.samples.isEmpty
            ? 'Ready. Press Start, then pick IF_B7.'
            : 'Stopped. Press Start for a new run.';
      case ScaleStatus.scanning:
        return kIsWeb
            ? 'Choose IF_B7 in the browser dialog…'
            : 'Looking for the scale…';
      case ScaleStatus.waiting:
        return 'No readings for a few seconds. The scale may have gone to sleep — turn it on and keep it close.';
      case ScaleStatus.live:
        final name = scanner.deviceName;
        return name == null || name.isEmpty
            ? 'Reading live.'
            : 'Reading $name live.';
      case ScaleStatus.wrongUnit:
        return 'The scale is not set to kilograms. Switch it to kg — the app converts to pounds itself.';
      case ScaleStatus.unsupported:
        return 'This device or browser cannot read Bluetooth advertisements. The Android app can; on the web use Chrome on Android with Experimental Web Platform features on.';
      case ScaleStatus.bluetoothOff:
        return 'Bluetooth is turned off.';
      case ScaleStatus.unauthorized:
        return 'Bluetooth permission was refused. Allow it in system settings, then try again.';
      case ScaleStatus.error:
        return scanner.error ?? 'Something went wrong.';
    }
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.scanner, required this.stats});

  final ScaleScanner scanner;
  final ScaleStats? stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final measurement = scanner.measurement;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Live readings',
                  style: context.theme.typography.baseSemibold,
                ),
                Text(
                  scanner.elapsed == Duration.zero
                      ? 'last 30 s'
                      : '${(scanner.elapsed.inMilliseconds / 1000).toStringAsFixed(1)} s',
                  style: context.theme.typography.sm.copyWith(
                    color: colors.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
          ScaleChart(
            samples: scanner.samples,
            averageKg: stats?.meanKg,
            placeholder: scanner.isRunning
                ? 'Waiting for readings'
                : 'Press Start',
          ),
          if (measurement != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Trimmed median ${measurement.medianLb.toStringAsFixed(1)} lb '
                '(${measurement.loLb.toStringAsFixed(1)}–${measurement.hiLb.toStringAsFixed(1)} lb, '
                '${measurement.count} readings)',
                style: context.theme.typography.sm.copyWith(
                  color: colors.mutedForeground,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.scanner, required this.stats});

  final ScaleScanner scanner;
  final ScaleStats? stats;

  @override
  Widget build(BuildContext context) {
    final stats = this.stats;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _StatTile(
              width: width,
              label: 'average',
              value: stats == null
                  ? '--'
                  : '${stats.meanKg.toStringAsFixed(2)} kg',
              detail: stats == null
                  ? ''
                  : '${stats.meanLb.toStringAsFixed(1)} lb',
            ),
            _StatTile(
              width: width,
              label: 'median',
              value: stats == null
                  ? '--'
                  : '${stats.medianKg.toStringAsFixed(2)} kg',
              detail: stats == null
                  ? ''
                  : '${stats.medianLb.toStringAsFixed(1)} lb',
            ),
            _StatTile(
              width: width,
              label: 'range',
              value: stats == null
                  ? '--'
                  : '${stats.minKg.toStringAsFixed(2)}–${stats.maxKg.toStringAsFixed(2)} kg',
              detail: stats == null
                  ? ''
                  : '${stats.minLb.toStringAsFixed(1)}–${stats.maxLb.toStringAsFixed(1)} lb',
            ),
            _StatTile(
              width: width,
              label: 'readings',
              value: stats == null ? '0' : '${stats.count}',
              detail:
                  '${(scanner.elapsed.inMilliseconds / 1000).toStringAsFixed(1)} s',
            ),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.width,
    required this.label,
    required this.value,
    required this.detail,
  });

  final double width;
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.35),
        border: Border.all(color: colors.border.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            label,
            style: typography.xs.copyWith(color: colors.mutedForeground),
          ),
          Text(value, style: typography.baseSemibold),
          Text(
            detail,
            style: typography.xs.copyWith(color: colors.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _WebNote extends StatelessWidget {
  const _WebNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Text(
      'On the web, Chrome needs chrome://flags/#enable-experimental-web-platform-features, '
      'and reading advertisements only works on Android (or macOS). The Android app '
      'needs no flags.',
      style: context.theme.typography.sm.copyWith(
        color: colors.mutedForeground,
      ),
    );
  }
}

class _HelpText extends StatelessWidget {
  const _HelpText();

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final style = context.theme.typography.sm.copyWith(
      color: colors.mutedForeground,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text('Before you start', style: context.theme.typography.baseSemibold),
        Text('• Turn the WH-C06 scale on and set it to kg.', style: style),
        Text(
          '• Turn HOLD/lock off (long-press TARE, choose L_OFF).',
          style: style,
        ),
        Text(
          '• The scale only broadcasts, so there is nothing to pair. Press Start and pick IF_B7.',
          style: style,
        ),
        Text(
          '• Readings arrive at about 8 Hz. The graph shows the last 30 seconds.',
          style: style,
        ),
      ],
    );
  }
}
