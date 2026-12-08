import 'package:flutter_test/flutter_test.dart';
import 'package:timer_guy/scale/scale_reading.dart';

void main() {
  group('decodeScaleFrame', () {
    test('reads the weight and the kg unit from the manufacturer data', () {
      // The WH-C06 frame shape from Planche's research note: 02 03 11, the
      // device's MAC, then the weight at bytes 10–11, big-endian hundredths.
      final frame = decodeScaleFrame([
        0x02, 0x03, 0x11, 0x2a, 0xc0, 0x19, 0x11, 0x22, 0xe2, 0x01,
        0x05, 0xdc, // 1500 -> 15.00 kg
        0x00, 0x00,
        0x01, // high nibble 0, low nibble 1 = kg
        0x2a,
        0x00,
      ]);

      expect(frame, isNotNull);
      expect(frame!.kg, 15);
      expect(frame.unit, 1);
      expect(frame.flag, 0);
      expect(frame.isKg, isTrue);
    });

    test('rejects a frame that is too short', () {
      expect(decodeScaleFrame([0x02, 0x03, 0x11]), isNull);
    });

    test('flags a scale that is not set to kg', () {
      final frame = decodeScaleFrame([
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0x03, 0xe8, // 1000 -> 10.00
        0, 0,
        0x02, // lb
        0, 0,
      ]);

      expect(frame, isNotNull);
      expect(frame!.unit, 2);
      expect(frame.isKg, isFalse);
    });
  });

  group('measureScaleWindow', () {
    test('takes the trimmed median, in pounds', () {
      final samples = [
        for (var i = 1; i <= 9; i++) ScaleSample(Duration(seconds: i), 10),
      ];

      final measured = measureScaleWindow(
        samples,
        from: Duration.zero,
        to: const Duration(seconds: 10),
      );

      expect(measured, isNotNull);
      expect(measured!.medianLb, 22);
      expect(measured.loLb, 22);
      expect(measured.hiLb, 22);
      expect(measured.count, 9);
    });

    test('leaves out the first and last half second', () {
      final samples = [
        ScaleSample(const Duration(milliseconds: 100), 50),
        ScaleSample(const Duration(milliseconds: 400), 50),
        ScaleSample(const Duration(milliseconds: 700), 10),
        ScaleSample(const Duration(milliseconds: 800), 10),
        ScaleSample(const Duration(milliseconds: 900), 10),
        ScaleSample(const Duration(milliseconds: 9600), 50),
      ];

      final measured = measureScaleWindow(
        samples,
        from: Duration.zero,
        to: const Duration(seconds: 10),
      );

      expect(measured, isNotNull);
      expect(measured!.count, 3);
      expect(measured.medianLb, 22);
    });

    test('needs at least three readings', () {
      final samples = [
        ScaleSample(const Duration(seconds: 2), 10),
        ScaleSample(const Duration(seconds: 3), 10),
      ];

      expect(
        measureScaleWindow(
          samples,
          from: Duration.zero,
          to: const Duration(seconds: 5),
        ),
        isNull,
      );
    });

    test('subtracts a zero from every reading and never goes below 0', () {
      final samples = [
        for (var i = 1; i <= 5; i++) ScaleSample(Duration(seconds: i), 10),
      ];

      final measured = measureScaleWindow(
        samples,
        from: Duration.zero,
        to: const Duration(seconds: 6),
        zeroKg: 12,
      );

      expect(measured, isNotNull);
      expect(measured!.medianLb, 0);
    });
  });

  group('ScaleStats', () {
    test('reports mean, median, min and max', () {
      final samples = [
        ScaleSample(const Duration(seconds: 1), 10),
        ScaleSample(const Duration(seconds: 2), 12),
        ScaleSample(const Duration(seconds: 3), 14),
      ];

      final stats = ScaleStats.from(samples);

      expect(stats, isNotNull);
      expect(stats!.meanKg, 12);
      expect(stats.medianKg, 12);
      expect(stats.minKg, 10);
      expect(stats.maxKg, 14);
      expect(stats.count, 3);
    });

    test('averages only the readings in the window', () {
      final samples = [
        ScaleSample(const Duration(seconds: 1), 10),
        ScaleSample(const Duration(seconds: 2), 12),
        ScaleSample(const Duration(milliseconds: 2600), 14),
        ScaleSample(const Duration(seconds: 3), 16),
      ];

      expect(meanKgInWindow(samples, const Duration(seconds: 3)), 14);
    });
  });
}
