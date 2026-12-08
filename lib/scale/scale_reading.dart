// The WH-C06 hanging scale's broadcasts, and what a run of readings adds up
// to. This is a Dart port of the decoding and averaging used by Planche:
// shared/scale.ts and docs/research/band_scale.md.
//
// The scale never opens a connection. It puts the weight in the manufacturer
// data of its Bluetooth LE advertisements, so this only listens.

import 'dart:math' as math;

/// The company ID the scale puts on its manufacturer data. It isn't WeiHeng's
/// own (it's TomTom's), so it can't prove a device is the scale.
const int scaleCompanyId = 0x0100;

const double lbPerKg = 2.20462;

/// One broadcast. [unit] is the low half of byte 14: 1 kg, 2 lb, 3 st, 4 jin.
/// [flag] is the high half, meaning unsettled.
class ScaleFrame {
  const ScaleFrame({required this.kg, required this.unit, required this.flag});

  final double kg;
  final int unit;
  final int flag;

  bool get isKg => unit == 1;
}

/// Manufacturer data without the company ID, as the BLE plugin hands it over.
/// Bytes 10–11 are the weight in hundredths, unsigned.
ScaleFrame? decodeScaleFrame(List<int> data) {
  if (data.length < 15) return null;
  final status = data[14] & 0xff;
  final raw = ((data[10] & 0xff) << 8) | (data[11] & 0xff);
  return ScaleFrame(kg: raw / 100, unit: status & 0x0f, flag: status >> 4);
}

/// Pounds of help from a reading, after taking off what the slack band weighs.
/// Never below 0.
double helpLb(double kg, double zeroKg) => math.max(0, (kg - zeroKg) * lbPerKg);

/// One reading, timed from the start of a run.
class ScaleSample {
  const ScaleSample(this.at, this.kg);

  final Duration at;
  final double kg;
}

/// The band's help during one hold: the median of the readings between [from]
/// and [to], leaving out the first and last half second, when you're still
/// getting in or already coming out. Too few readings, and it's null.
class ScaleMeasurement {
  const ScaleMeasurement({
    required this.medianLb,
    required this.loLb,
    required this.hiLb,
    required this.count,
  });

  final double medianLb;
  final double loLb;
  final double hiLb;
  final int count;
}

double _roundHalf(double value) => (value * 2).roundToDouble() / 2;

ScaleMeasurement? measureScaleWindow(
  List<ScaleSample> rows, {
  required Duration from,
  required Duration to,
  double zeroKg = 0,
}) {
  final start = from + const Duration(milliseconds: 500);
  final end = to - const Duration(milliseconds: 500);
  final values =
      rows
          .where((row) => row.at >= start && row.at <= end)
          .map((row) => helpLb(row.kg, zeroKg))
          .toList()
        ..sort();
  if (values.length < 3) return null;

  final middle = values.length >> 1;
  final median = values.length.isOdd
      ? values[middle]
      : (values[middle - 1] + values[middle]) / 2;

  return ScaleMeasurement(
    medianLb: _roundHalf(median),
    loLb: _roundHalf(values.first),
    hiLb: _roundHalf(values.last),
    count: values.length,
  );
}

/// What a run of readings looked like: the mean, median, min and max.
class ScaleStats {
  const ScaleStats({
    required this.meanKg,
    required this.medianKg,
    required this.minKg,
    required this.maxKg,
    required this.count,
    required this.span,
  });

  final double meanKg;
  final double medianKg;
  final double minKg;
  final double maxKg;
  final int count;
  final Duration span;

  double get meanLb => meanKg * lbPerKg;
  double get medianLb => medianKg * lbPerKg;
  double get minLb => minKg * lbPerKg;
  double get maxLb => maxKg * lbPerKg;

  static ScaleStats? from(List<ScaleSample> samples) {
    if (samples.isEmpty) return null;

    final kg = samples.map((sample) => sample.kg).toList()..sort();
    final total = kg.fold<double>(0, (sum, value) => sum + value);
    final middle = kg.length >> 1;
    final median = kg.length.isOdd
        ? kg[middle]
        : (kg[middle - 1] + kg[middle]) / 2;

    return ScaleStats(
      meanKg: total / kg.length,
      medianKg: median,
      minKg: kg.first,
      maxKg: kg.last,
      count: kg.length,
      span: samples.last.at,
    );
  }
}

/// The mean of the readings in the [window] ending at [now]. Used to steady
/// the big number while the raw readings jump around.
double? meanKgInWindow(
  List<ScaleSample> samples,
  Duration now, {
  Duration window = const Duration(seconds: 1),
}) {
  final cutoff = now - window;
  var total = 0.0;
  var count = 0;
  for (var i = samples.length - 1; i >= 0; i--) {
    final sample = samples[i];
    if (sample.at < cutoff) break;
    total += sample.kg;
    count++;
  }
  return count == 0 ? null : total / count;
}
