// Listens for the WH-C06 hanging scale's broadcasts and keeps the readings
// from the current run. The scale never connects, so there is nothing to pair
// with: scanning for its advertisement data is the whole connection.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:timer_guy/scale/scale_reading.dart';
import 'package:universal_ble/universal_ble.dart';

enum ScaleStatus {
  /// Not listening. This is also the state after Stop.
  idle,

  /// This device or browser has no way to read Bluetooth advertisements.
  unsupported,

  /// Bluetooth is turned off.
  bluetoothOff,

  /// Bluetooth permission was refused.
  unauthorized,

  /// Scanning/choosing a scale, but no readings have arrived yet.
  scanning,

  /// Readings were arriving, but none have for a few seconds.
  waiting,

  /// Readings are coming in.
  live,

  /// The scale is not set to kilograms. The weight bytes can't be trusted.
  wrongUnit,

  /// Something went wrong. [ScaleScanner.error] says what.
  error,
}

/// Owns the scan and the run's readings. A widget can listen to it and rebuild
/// the live graph.
class ScaleScanner extends ChangeNotifier {
  static const Duration _silenceBeforeWaiting = Duration(seconds: 3);
  static const Duration _silenceBeforeRestart = Duration(seconds: 10);
  static const int _maxSamples = 12000; // roughly 20 minutes at 10 Hz

  static final ScanFilter _filter = ScanFilter(
    withManufacturerData: [
      ManufacturerDataFilter(companyIdentifier: scaleCompanyId),
    ],
  );

  static final PlatformConfig _platformConfig = PlatformConfig(
    android: AndroidOptions(scanMode: AndroidScanMode.lowLatency, legacy: true),
  );

  final List<ScaleSample> _samples = [];
  final Stopwatch _stopwatch = Stopwatch();

  StreamSubscription<BleDevice>? _subscription;
  Timer? _watchdog;
  DateTime? _lastSampleAt;
  DateTime? _lastRestartAt;
  bool _disposed = false;

  ScaleStatus _status = ScaleStatus.idle;
  String? _error;
  String? _deviceName;

  ScaleStatus get status => _status;
  String? get error => _error;
  String? get deviceName => _deviceName;

  /// The readings from this run, oldest first.
  List<ScaleSample> get samples => List.unmodifiable(_samples);

  /// How long the run has been going. Frozen while stopped.
  Duration get elapsed => _stopwatch.elapsed;

  bool get isRunning =>
      _status == ScaleStatus.scanning ||
      _status == ScaleStatus.waiting ||
      _status == ScaleStatus.live ||
      _status == ScaleStatus.wrongUnit;

  double? get latestKg => _samples.isEmpty ? null : _samples.last.kg;

  /// A one-second average, so the big number doesn't twitch with every packet.
  double? get steadyKg => meanKgInWindow(_samples, elapsed);

  ScaleStats? get stats => ScaleStats.from(_samples);

  /// The trimmed median used by Planche, in pounds, over the whole run.
  ScaleMeasurement? get measurement =>
      measureScaleWindow(_samples, from: Duration.zero, to: elapsed);

  Future<void> start() async {
    if (isRunning) return;

    _samples.clear();
    _error = null;
    _deviceName = null;
    _lastSampleAt = null;
    _lastRestartAt = null;
    _stopwatch
      ..reset()
      ..start();
    _setStatus(ScaleStatus.scanning);
    _subscribe();

    try {
      // The browser's device chooser must be opened while the Start tap is
      // still a user gesture, so on the web there is no platform round trip
      // before startScan.
      if (!kIsWeb) {
        final availability = await UniversalBle.getBluetoothAvailabilityState();
        if (availability == AvailabilityState.unsupported) {
          _finish(ScaleStatus.unsupported);
          return;
        }
        if (availability == AvailabilityState.poweredOff ||
            availability == AvailabilityState.resetting) {
          _finish(ScaleStatus.bluetoothOff);
          return;
        }
        if (availability == AvailabilityState.unauthorized) {
          _finish(ScaleStatus.unauthorized);
          return;
        }

        await UniversalBle.requestPermissions();
      }

      await UniversalBle.startScan(
        scanFilter: _filter,
        platformConfig: _platformConfig,
        // Keep every advertisement: the weight is the payload, and a device
        // deduplicated after the chooser would never report one.
        skipDuplicates: false,
      );

      if (!isRunning) {
        // Stop was pressed while the chooser was open.
        unawaited(UniversalBle.stopScan().catchError((_) {}));
        return;
      }
      _setStatus(ScaleStatus.scanning);
      _watchdog ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } on UniversalBleException catch (e) {
      _handleStartError(e);
    } catch (e) {
      _handleStartError(e);
    }
  }

  Future<void> stop() async {
    if (!isRunning) return;

    _stopwatch.stop();
    _lastSampleAt = null;
    await _endScan();
    _setStatus(ScaleStatus.idle);
  }

  Future<void> _endScan() async {
    _watchdog?.cancel();
    _watchdog = null;

    await _subscription?.cancel();
    _subscription = null;

    try {
      await UniversalBle.stopScan();
    } catch (_) {
      // The scan may already have ended (or the browser already closed it).
    }
  }

  void _subscribe() {
    unawaited(_subscription?.cancel());
    _subscription = UniversalBle.scanStream.listen(
      _onScanResult,
      onError: (Object error) {
        _error = error.toString();
        _setStatus(ScaleStatus.error);
      },
    );
  }

  void _onScanResult(BleDevice device) {
    if (!isRunning) return;

    // The web backend reports the chosen device even when this browser can't
    // receive its advertisements (notably Chrome on Linux). Say so plainly
    // instead of waiting forever.
    if (kIsWeb && !device.receivesAdvertisements) {
      _error =
          'This browser cannot receive Bluetooth advertisements. '
          'Chrome on Android with Experimental Web Platform features does; '
          'the Android app needs no flags.';
      _stopwatch.stop();
      unawaited(_endScan());
      _setStatus(ScaleStatus.unsupported);
      return;
    }

    ManufacturerData? data;
    for (final candidate in device.manufacturerDataList) {
      if (candidate.companyId == scaleCompanyId) {
        data = candidate;
        break;
      }
    }
    if (data == null) return;

    final frame = decodeScaleFrame(data.payload);
    if (frame == null) return;

    _deviceName = device.name ?? _deviceName;
    _lastSampleAt = DateTime.now();

    // Only kg is decoded the same way by every WH-C06 project. In lb the
    // weight bytes may be hundredths of a kilogram or of a pound.
    if (!frame.isKg) {
      _setStatus(ScaleStatus.wrongUnit);
      return;
    }

    _samples.add(ScaleSample(_stopwatch.elapsed, frame.kg));
    if (_samples.length > _maxSamples) {
      _samples.removeRange(0, _samples.length - _maxSamples);
    }
    _setStatus(ScaleStatus.live);
  }

  void _tick() {
    if (!isRunning) return;

    final lastSampleAt = _lastSampleAt;
    if (lastSampleAt != null) {
      final quiet = DateTime.now().difference(lastSampleAt);
      if (quiet >= _silenceBeforeWaiting && _status == ScaleStatus.live) {
        _setStatus(ScaleStatus.waiting);
      }
      final lastRestartAt = _lastRestartAt;
      final canRestart =
          lastRestartAt == null ||
          DateTime.now().difference(lastRestartAt) >= _silenceBeforeRestart;
      if (quiet >= _silenceBeforeRestart &&
          !kIsWeb &&
          _status == ScaleStatus.waiting &&
          canRestart) {
        // Chrome and BlueZ both go quiet sometimes. On native platforms the
        // scan can be restarted without asking the user to pick again.
        _lastRestartAt = DateTime.now();
        unawaited(_restartScan());
      }
    }
  }

  Future<void> _restartScan() async {
    if (!isRunning) return;
    try {
      await UniversalBle.stopScan();
      await UniversalBle.startScan(
        scanFilter: _filter,
        platformConfig: _platformConfig,
        skipDuplicates: false,
      );
      if (isRunning) _setStatus(ScaleStatus.scanning);
    } catch (e) {
      _error = e.toString();
      _setStatus(ScaleStatus.error);
    }
  }

  void _finish(ScaleStatus status, {String? message}) {
    _stopwatch.stop();
    if (message != null) _error = message;
    unawaited(_endScan());
    _setStatus(status);
  }

  void _handleStartError(Object error) {
    // Closing the browser's chooser isn't an error worth showing.
    final message = error.toString();
    final cancelled =
        (error is UniversalBleException &&
            error.code == UniversalBleErrorCode.deviceNotFound) ||
        message.toLowerCase().contains('cancel') ||
        message.toLowerCase().contains('not found');

    if (cancelled) {
      _stopwatch.stop();
      unawaited(_endScan());
      _setStatus(ScaleStatus.idle);
      return;
    }

    final code = error is UniversalBleException ? error.code : null;
    final unsupported =
        code == UniversalBleErrorCode.notSupported ||
        code == UniversalBleErrorCode.notImplemented ||
        code == UniversalBleErrorCode.webBluetoothGloballyDisabled ||
        message.toLowerCase().contains('not supported') ||
        message.toLowerCase().contains('globally disabled') ||
        message.toLowerCase().contains('secure context');
    final unauthorized =
        code == UniversalBleErrorCode.bluetoothNotAllowed ||
        code == UniversalBleErrorCode.bluetoothUnauthorized ||
        code == UniversalBleErrorCode.accessDenied;
    final off =
        code == UniversalBleErrorCode.bluetoothNotAvailable ||
        code == UniversalBleErrorCode.bluetoothNotEnabled;

    _error = error is UniversalBleException ? error.message : message;
    _finish(
      unsupported
          ? ScaleStatus.unsupported
          : unauthorized
          ? ScaleStatus.unauthorized
          : off
          ? ScaleStatus.bluetoothOff
          : ScaleStatus.error,
    );
  }

  void _setStatus(ScaleStatus status) {
    _status = status;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _watchdog?.cancel();
    _watchdog = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(UniversalBle.stopScan().catchError((_) {}));
    super.dispose();
  }
}
