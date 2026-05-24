import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../config/beacon_config.dart';

class BeaconEvent {
  const BeaconEvent({
    required this.beaconId,
    required this.detected,
    this.rssi,
    this.consecutiveMisses = 0,
  });
  final String beaconId;
  final bool detected;
  final int? rssi;
  final int consecutiveMisses;
}

class BeaconService {
  BeaconService._();
  static final BeaconService instance = BeaconService._();

  final _controller = StreamController<BeaconEvent>.broadcast();
  Stream<BeaconEvent> get events => _controller.stream;

  StreamSubscription<List<ScanResult>>? _scanSub;
  Timer? _checkTimer;
  bool _running = false;

  DateTime? _lastDetectedAt;
  int? _latestRssi;
  int _consecutiveMisses = 0;
  bool _isDetected = false;

  Future<bool> start() async {
    if (_running) return true;

    // ── 1. 하드웨어 지원 확인 ──────────────────────────────────────────
    if (!await FlutterBluePlus.isSupported) {
      debugPrint('[BeaconService] BLE 미지원 기기');
      return false;
    }

    // ── 2. Android 런타임 권한 요청 ────────────────────────────────────
    if (defaultTargetPlatform == TargetPlatform.android) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse, // iBeacon 제조사 데이터 수신에 필요
      ].request();

      final scanGranted =
          statuses[Permission.bluetoothScan] == PermissionStatus.granted;
      final connectGranted =
          statuses[Permission.bluetoothConnect] == PermissionStatus.granted;
      final locationGranted =
          statuses[Permission.locationWhenInUse] == PermissionStatus.granted;

      debugPrint('[BeaconService] BLUETOOTH_SCAN: $scanGranted  '
          'BLUETOOTH_CONNECT: $connectGranted  LOCATION: $locationGranted');

      if (!scanGranted) {
        debugPrint('[BeaconService] BLUETOOTH_SCAN 권한 거부 → 스캔 불가');
        return false;
      }
    }

    // ── 3. BLE 어댑터 ON 확인 ──────────────────────────────────────────
    final adapterState = await FlutterBluePlus.adapterState.first;
    if (adapterState != BluetoothAdapterState.on) {
      debugPrint('[BeaconService] BLE 꺼짐 상태: $adapterState → 켜기 요청');
      try {
        await FlutterBluePlus.turnOn();
      } catch (e) {
        debugPrint('[BeaconService] BLE 활성화 실패: $e');
        return false;
      }
    }

    _running = true;
    _consecutiveMisses = 0;
    _isDetected = false;
    _lastDetectedAt = null;
    _latestRssi = null;

    try {
      await FlutterBluePlus.startScan(
        androidScanMode: AndroidScanMode.lowLatency,
        continuousUpdates: true,
      );
      _scanSub = FlutterBluePlus.scanResults.listen(_onScanResults);
      _checkTimer = Timer.periodic(BeaconConfig.scanCheckInterval, _onCheckTick);
      debugPrint('[BeaconService] 스캔 시작 성공');
      return true;
    } catch (e) {
      _running = false;
      debugPrint('[BeaconService] 스캔 시작 실패: $e');
      return false;
    }
  }

  Future<void> stop() async {
    _running = false;
    _checkTimer?.cancel();
    _checkTimer = null;
    await _scanSub?.cancel();
    _scanSub = null;
    _consecutiveMisses = 0;
    _isDetected = false;
    _lastDetectedAt = null;
    _latestRssi = null;
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  void _onScanResults(List<ScanResult> results) {
    // 스캔된 모든 기기 로그 (진단용)
    for (final r in results) {
      final mac = r.device.remoteId.str;
      final rssi = r.rssi;
      final mfrKeys = r.advertisementData.manufacturerData.keys.toList();
      debugPrint('[BLE_SCAN] mac=$mac  rssi=$rssi  mfrKeys=$mfrKeys');
    }

    for (final r in results) {
      if (_isTargetBeacon(r)) {
        // 수신 시간이 3초 이내인 결과만 유효로 처리 (캐시된 오래된 결과 무시)
        final age = DateTime.now().difference(r.timeStamp);
        if (age <= const Duration(seconds: 3)) {
          _lastDetectedAt = DateTime.now();
          _latestRssi = r.rssi;
          debugPrint('[BeaconService] 타겟 비콘 감지! rssi=${r.rssi} age=${age.inMilliseconds}ms');
        }
        break;
      }
    }
  }

  void _onCheckTick(Timer _) {
    final now = DateTime.now();
    final lastSeen = _lastDetectedAt;
    final latestRssi = _latestRssi;

    final recentlySeen = lastSeen != null &&
        now.difference(lastSeen) <= BeaconConfig.beaconDetectTimeout;

    if (recentlySeen && latestRssi != null) {
      final threshold = _isDetected
          ? BeaconConfig.rssiDepartureThreshold
          : BeaconConfig.rssiThreshold;

      if (latestRssi >= threshold) {
        _consecutiveMisses = 0;
        _isDetected = true;
        _controller.add(BeaconEvent(
          beaconId: BeaconConfig.sotongBeaconId,
          detected: true,
          rssi: latestRssi,
          consecutiveMisses: 0,
        ));
        return;
      }
    }

    _consecutiveMisses++;
    if (_consecutiveMisses >= BeaconConfig.consecutiveMissesForAway) {
      _isDetected = false;
    }
    debugPrint('[BeaconService] miss #$_consecutiveMisses (recentlySeen=$recentlySeen rssi=$latestRssi)');
    _controller.add(BeaconEvent(
      beaconId: BeaconConfig.sotongBeaconId,
      detected: false,
      rssi: recentlySeen ? latestRssi : null,
      consecutiveMisses: _consecutiveMisses,
    ));
  }

  // MAC 일치 (Android 12+ 랜덤화로 신뢰도 낮음) 또는 iBeacon UUID 일치
  bool _isTargetBeacon(ScanResult r) {
    // MAC 매칭 (랜덤화 전 기기에서만 동작)
    if (r.device.remoteId.str.toUpperCase() ==
        BeaconConfig.e7Mac.toUpperCase()) {
      debugPrint('[BeaconService] MAC 매칭 성공');
      return true;
    }

    // iBeacon UUID / Major / Minor 매칭
    for (final entry in r.advertisementData.manufacturerData.entries) {
      // iBeacon은 Apple 회사 ID(0x004C = 76) 사용
      debugPrint('[BeaconService] manufacturerData key=${entry.key} data=${entry.value}');
      if (_matchesIBeacon(entry.value)) {
        debugPrint('[BeaconService] iBeacon 매칭 성공 companyId=${entry.key}');
        return true;
      }
    }
    return false;
  }

  // iBeacon: [0x02][0x15] + 16B UUID + 2B Major + 2B Minor + 1B TxPower
  bool _matchesIBeacon(List<int> data) {
    if (data.length < 23) return false;
    if (data[0] != 0x02 || data[1] != 0x15) return false;

    final uuid = _bytesToUuid(data.sublist(2, 18)).toUpperCase();
    final major = (data[18] << 8) | data[19];
    final minor = (data[20] << 8) | data[21];

    debugPrint('[BeaconService] iBeacon 파싱 → uuid=$uuid major=$major minor=$minor');

    return uuid == BeaconConfig.e7Uuid.toUpperCase() &&
        major == BeaconConfig.e7Major &&
        minor == BeaconConfig.e7Minor;
  }

  String _bytesToUuid(List<int> b) {
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}
