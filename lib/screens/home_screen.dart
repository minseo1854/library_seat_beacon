import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config/beacon_config.dart';
import '../models/reading_room.dart';
import '../models/reservation.dart';
import '../services/beacon_service.dart';
import '../services/firebase_service.dart';
import 'admin_screen.dart';
import 'login_screen.dart';
import 'seat_map_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.userId, required this.userName});
  final String userId;
  final String userName;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color _primaryBlue = Color(0xFF5B6FE8);
  static const Duration demoSeatBaseDuration = Duration(minutes: 3);
  static const Duration demoAwayLimit = Duration(seconds: 30);
  static const Duration demoOutingLimit = Duration(seconds: 60);
  static const Duration demoAutoExtendThreshold = Duration(seconds: 10);
  static const Duration demoAutoExtendDuration = Duration(minutes: 3);

  int _selectedIndex = 0;
  Reservation? _reservation;
  Timer? _timer;
  StreamSubscription<BeaconEvent>? _beaconSub;
  DateTime? _awayStartedAt;
  DateTime? _outingStartedAt;
  bool _insideLibrary = true;
  bool _beaconDetected = true;
  // BLE 스캔이 실제로 성공적으로 시작된 경우만 true.
  // 웹(크롬) / BLE 미지원 / 권한 거부 시 false → 자동 연장 안 함 → 만료 시 자동 반납.
  bool _beaconActive = false;
  String _lastEvent = '입실 인증 완료';

  final List<ReadingRoom> _rooms = const [
    ReadingRoom(id: 'room_sae_1', name: '[중앙도서관] 새동지 1열람실 (2층)', totalSeats: 123, availableSeats: 123),
    ReadingRoom(id: 'room_sae_2', name: '[중앙도서관] 새동지 2열람실(3층)', totalSeats: 130, availableSeats: 130),
    ReadingRoom(id: 'room_sotong', name: '[중앙도서관] 2층 열람실 소통줄기', totalSeats: 102, availableSeats: 102),
    ReadingRoom(id: 'room_3f', name: '[중앙도서관] 3층 열람실 사유잎새', totalSeats: 228, availableSeats: 228),
  ];

  @override
  void initState() {
    super.initState();
    _syncInitialFirebaseState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _runPolicyTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _beaconSub?.cancel();
    BeaconService.instance.stop();
    super.dispose();
  }

  bool get _isBeaconManaged {
    final r = _reservation;
    return r != null &&
        r.roomId == BeaconConfig.sotongRoomId &&
        BeaconConfig.coveredSeats.contains(r.seatNumber);
  }

  // 소통줄기 1~6번 좌석 예약 시에만 E7 비콘 스캔을 시작한다.
  // 상태 전환 알고리즘 (이미지 4.8 기준):
  //   BLE 연속 2회 미감지 → 자리비움
  //   BLE 재감지 → 착석 복귀 (Away 타이머 취소)
  Future<void> _startBeaconIfNeeded(Reservation r) async {
    if (r.roomId != BeaconConfig.sotongRoomId ||
        !BeaconConfig.coveredSeats.contains(r.seatNumber)) {
      return;
    }

    // 웹(크롬)에서는 BLE 미지원 → 비콘 서비스 시작하지 않음.
    // _beaconActive = false 로 유지되어 만료 시 자동 반납만 동작.
    if (kIsWeb) return;

    final started = await BeaconService.instance.start();
    if (mounted) setState(() => _beaconActive = started);
    _beaconSub = BeaconService.instance.events.listen((event) {
      if (!mounted || _reservation == null) return;
      // 외출 중에는 비콘 이벤트로 상태를 바꾸지 않는다.
      if (!_insideLibrary) return;

      if (event.detected) {
        // ── 자리비움 → 착석 복귀 ───────────────────────────────────────
        if (!_beaconDetected) {
          setState(() {
            _beaconDetected = true;
            _awayStartedAt = null;
            _lastEvent = 'BLE 재감지 → 착석 복귀 (${event.rssi} dBm)';
            _reservation = _reservation!.copyWith(status: 'seated');
          });
          FirebaseService.instance.updateBeaconSignal(
            userId: widget.userId,
            roomId: _reservation!.roomId,
            roomName: _reservation!.roomName,
            seatNumber: _reservation!.seatNumber,
            beaconId: event.beaconId,
            detected: true,
            rssi: event.rssi,
          );
        }
      } else {
        // ── 착석 → 자리비움: BLE 연속 2회 미감지 ─────────────────────
        if (_beaconDetected &&
            event.consecutiveMisses >= BeaconConfig.consecutiveMissesForAway) {
          setState(() {
            _beaconDetected = false;
            _awayStartedAt = DateTime.now();
            _lastEvent = 'BLE 연속 ${event.consecutiveMisses}회 미감지 → 자리비움';
            _reservation = _reservation!.copyWith(status: 'away');
          });
          _showAwayAlert();
          FirebaseService.instance.updateBeaconSignal(
            userId: widget.userId,
            roomId: _reservation!.roomId,
            roomName: _reservation!.roomName,
            seatNumber: _reservation!.seatNumber,
            beaconId: event.beaconId,
            detected: false,
            rssi: event.rssi,
          );
        }
      }
    });
  }

  void _showAwayAlert() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('자리 이탈 감지'),
        content: const Text('거리가 벗어났습니다.\n30초 안에 착석하지 않으면 자동으로 반납됩니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  Future<void> _stopBeacon() async {
    await _beaconSub?.cancel();
    _beaconSub = null;
    await BeaconService.instance.stop();
    if (mounted) setState(() => _beaconActive = false);
  }

  Future<void> _syncInitialFirebaseState() async {
    try {
      await FirebaseService.instance.upsertUser(userId: widget.userId, userName: widget.userName, insideLibrary: true);
      await FirebaseService.instance.seedRooms(_rooms);
      await FirebaseService.instance.logAttendance(userId: widget.userId, type: 'entry');
    } catch (e) {
      _show('초기 Firestore 동기화 실패: $e');
    }
  }

  Future<void> _navigateToSeatMap(ReadingRoom room) async {
    if (_reservation != null) {
      _show('이미 사용 중인 좌석이 있어. 먼저 반납해줘.');
      return;
    }
    final result = await Navigator.push<Reservation>(
      context,
      MaterialPageRoute(builder: (_) => SeatMapScreen(room: room, userId: widget.userId, userName: widget.userName)),
    );
    if (result != null && mounted) {
      setState(() {
        _reservation = result;
        _insideLibrary = true;
        _beaconDetected = true;
        _awayStartedAt = null;
        _outingStartedAt = null;
        _lastEvent = '${result.seatNumber}번 좌석 예약';
      });
      _show('${result.seatNumber}번 좌석 예약 완료');
      await _startBeaconIfNeeded(result);
    }
  }

  Future<void> _cancelReservation({String reason = 'manual_cancel'}) async {
    final r = _reservation;
    if (r == null) return;
    await FirebaseService.instance.cancelReservation(
      userId: widget.userId,
      roomId: r.roomId,
      roomName: r.roomName,
      seatNumber: r.seatNumber,
      reason: reason,
    );
    await _stopBeacon();
    setState(() {
      _reservation = null;
      _awayStartedAt = null;
      _outingStartedAt = null;
      _beaconDetected = true;
      _insideLibrary = true;
      _lastEvent = '좌석 반납';
    });
    _show('좌석 반납 됨.');
  }

  Future<void> _extendReservation({bool auto = false}) async {
    final r = _reservation;
    if (r == null) return;
    final newExpireAt = r.expireAt.add(demoAutoExtendDuration);
    await FirebaseService.instance.extendReservation(
      userId: widget.userId,
      roomId: r.roomId,
      seatNumber: r.seatNumber,
      newExpireAt: newExpireAt,
    );
    setState(() {
      _reservation = r.copyWith(expireAt: newExpireAt, status: 'seated', autoExtendCount: r.autoExtendCount + 1);
      _lastEvent = auto ? '자동 연장 완료' : '수동 연장 완료';
    });
    _show(auto ? '만료 10분 전 비콘 감지로 자동 연장됐어.' : '좌석 시간이 연장됐어.');
  }

  Future<void> _toggleBeacon() async {
    final r = _reservation;
    if (r == null || !_insideLibrary) return;
    final detected = !_beaconDetected;
    setState(() {
      _beaconDetected = detected;
      _awayStartedAt = detected ? null : DateTime.now();
      _lastEvent = detected ? '원좌석 비콘 재감지' : '자리비움 시작';
      _reservation = r.copyWith(status: detected ? 'seated' : 'away');
    });
    await FirebaseService.instance.updateBeaconSignal(
      userId: widget.userId,
      roomId: r.roomId,
      roomName: r.roomName,
      seatNumber: r.seatNumber,
      beaconId: FirebaseService.instance.beaconIdForSeat(r.roomId, r.seatNumber),
      detected: detected,
      rssi: detected ? -58 : null,
    );
  }

  Future<void> _startOuting() async {
    final r = _reservation;
    if (r == null) return;
    setState(() {
      _insideLibrary = false;
      _beaconDetected = false;
      _outingStartedAt = DateTime.now();
      _awayStartedAt = null;
      _reservation = r.copyWith(status: 'outing');
      _lastEvent = '외출 인증 완료';
    });
    await FirebaseService.instance.updateGateStatus(
      userId: widget.userId,
      roomId: r.roomId,
      roomName: r.roomName,
      seatNumber: r.seatNumber,
      insideLibrary: false,
    );
  }

  Future<void> _returnFromOuting() async {
    final r = _reservation;
    if (r == null) return;
    setState(() {
      _insideLibrary = true;
      _beaconDetected = true;
      _outingStartedAt = null;
      _reservation = r.copyWith(status: 'seated');
      _lastEvent = '복귀 인증 완료';
    });
    await FirebaseService.instance.updateGateStatus(
      userId: widget.userId,
      roomId: r.roomId,
      roomName: r.roomName,
      seatNumber: r.seatNumber,
      insideLibrary: true,
    );
  }

  Future<void> _runPolicyTick() async {
    final r = _reservation;
    if (r == null) return;
    final now = DateTime.now();
    if (!_insideLibrary && _outingStartedAt != null) {
      if (now.difference(_outingStartedAt!) >= demoOutingLimit) {
        await _cancelReservation(reason: 'outing_timeout');
      } else {
        if (mounted) setState(() {});
      }
      return;
    }
    if (_insideLibrary && !_beaconDetected && _awayStartedAt != null) {
      if (now.difference(_awayStartedAt!) >= demoAwayLimit) {
        await _cancelReservation(reason: 'away_timeout');
      } else {
        if (mounted) setState(() {});
      }
      return;
    }
    final remain = r.expireAt.difference(now);
    // BLE가 실제로 켜져 있고 착석 감지 중일 때만 자동 연장.
    // 웹(크롬) / BLE 미지원 환경에서는 _beaconActive=false → 자동 연장 안 함 → 만료 시 자동 반납.
    final bleConfirmed = _beaconActive && _insideLibrary && _beaconDetected;
    if (remain <= demoAutoExtendThreshold && bleConfirmed) {
      await _extendReservation(auto: true);
    } else if (remain <= Duration.zero) {
      await _cancelReservation(reason: 'expired');
    } else {
      if (mounted) setState(() {});
    }
  }

  String _remainText(DateTime? target) {
    if (target == null) return '00:00';
    final d = target.difference(DateTime.now());
    if (d.isNegative) return '00:00';
    return '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  String _durationRemainText(DateTime? startedAt, Duration limit) {
    if (startedAt == null) return '00:00';
    final remain = limit - DateTime.now().difference(startedAt);
    if (remain.isNegative) return '00:00';
    return '${remain.inMinutes.toString().padLeft(2, '0')}:${(remain.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  void _show(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)..clearSnackBars()..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _ReadingRoomTab(
        rooms: _rooms,
        reservation: _reservation,
        onRoomTap: _navigateToSeatMap,
        onCancelReservation: _cancelReservation,
        onExtendReservation: _extendReservation,
        onToggleBeacon: _toggleBeacon,
        onStartOuting: _startOuting,
        onReturnFromOuting: _returnFromOuting,
        insideLibrary: _insideLibrary,
        beaconDetected: _beaconDetected,
        isBeaconManaged: _isBeaconManaged,
        lastEvent: _lastEvent,
        seatRemain: _remainText(_reservation?.expireAt),
        awayRemain: _durationRemainText(_awayStartedAt, demoAwayLimit),
        outingRemain: _durationRemainText(_outingStartedAt, demoOutingLimit),
      ),
      _MobileCardTab(userId: widget.userId, userName: widget.userName),
      AdminScreen(roomId: _reservation?.roomId),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      drawer: _AppDrawer(userId: widget.userId, userName: widget.userName),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Builder(builder: (ctx) => IconButton(icon: const Icon(Icons.menu, color: Colors.black87, size: 28), onPressed: () => Scaffold.of(ctx).openDrawer())),
        title: Image.asset('assets/images/gnu_logo.png', height: 40),
        centerTitle: true,
        bottom: PreferredSize(preferredSize: const Size.fromHeight(1), child: Container(height: 1, color: Colors.grey[200])),
      ),
      body: IndexedStack(index: _selectedIndex, children: tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        selectedItemColor: _primaryBlue,
        unselectedItemColor: Colors.grey,
        backgroundColor: Colors.white,
        elevation: 8,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: '홈'),
          BottomNavigationBarItem(icon: Icon(Icons.credit_card_outlined), activeIcon: Icon(Icons.credit_card), label: '모바일 이용증'),
          BottomNavigationBarItem(icon: Icon(Icons.dashboard_outlined), activeIcon: Icon(Icons.dashboard), label: '관리자'),
        ],
      ),
    );
  }
}

class _ReadingRoomTab extends StatelessWidget {
  const _ReadingRoomTab({
    required this.rooms,
    required this.reservation,
    required this.onRoomTap,
    required this.onCancelReservation,
    required this.onExtendReservation,
    required this.onToggleBeacon,
    required this.onStartOuting,
    required this.onReturnFromOuting,
    required this.insideLibrary,
    required this.beaconDetected,
    required this.isBeaconManaged,
    required this.lastEvent,
    required this.seatRemain,
    required this.awayRemain,
    required this.outingRemain,
  });

  final List<ReadingRoom> rooms;
  final Reservation? reservation;
  final void Function(ReadingRoom) onRoomTap;
  final Future<void> Function({String reason}) onCancelReservation;
  final Future<void> Function({bool auto}) onExtendReservation;
  final Future<void> Function() onToggleBeacon;
  final Future<void> Function() onStartOuting;
  final Future<void> Function() onReturnFromOuting;
  final bool insideLibrary;
  final bool beaconDetected;
  final bool isBeaconManaged;
  final String lastEvent;
  final String seatRemain;
  final String awayRemain;
  final String outingRemain;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        if (reservation != null)
          _ReservationCard(
            reservation: reservation!,
            insideLibrary: insideLibrary,
            beaconDetected: beaconDetected,
            isBeaconManaged: isBeaconManaged,
            lastEvent: lastEvent,
            seatRemain: seatRemain,
            awayRemain: awayRemain,
            outingRemain: outingRemain,
            onCancel: () => onCancelReservation(reason: 'manual_cancel'),
            onExtend: () => onExtendReservation(auto: false),
            onToggleBeacon: onToggleBeacon,
            onStartOuting: onStartOuting,
            onReturnFromOuting: onReturnFromOuting,
          ),
        if (reservation != null) const SizedBox(height: 14),
        ...rooms.map((room) => _RoomCard(room: room, onTap: () => onRoomTap(room))),
      ],
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    required this.reservation,
    required this.insideLibrary,
    required this.beaconDetected,
    required this.isBeaconManaged,
    required this.lastEvent,
    required this.seatRemain,
    required this.awayRemain,
    required this.outingRemain,
    required this.onCancel,
    required this.onExtend,
    required this.onToggleBeacon,
    required this.onStartOuting,
    required this.onReturnFromOuting,
  });

  final Reservation reservation;
  final bool insideLibrary;
  final bool beaconDetected;
  final bool isBeaconManaged;
  final String lastEvent;
  final String seatRemain;
  final String awayRemain;
  final String outingRemain;
  final VoidCallback onCancel;
  final VoidCallback onExtend;
  final VoidCallback onToggleBeacon;
  final VoidCallback onStartOuting;
  final VoidCallback onReturnFromOuting;

  Color get statusColor {
    switch (reservation.status) {
      case 'away':
        return Colors.orange;
      case 'outing':
        return Colors.purple;
      default:
        return const Color(0xFF5B6FE8);
    }
  }

  String get statusLabel {
    switch (reservation.status) {
      case 'away':
        return '자리비움';
      case 'outing':
        return '외출';
      default:
        return '착석';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: const Color(0xFFF8F9FF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: statusColor.withValues(alpha: .25))),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('내 좌석 · ${reservation.seatNumber}번', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                _Chip(label: statusLabel, color: statusColor),
              ],
            ),
            const SizedBox(height: 8),
            Text(reservation.roomName, style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MiniInfo(label: '만료까지', value: seatRemain),
                _MiniInfo(label: '자리비움', value: awayRemain),
                _MiniInfo(label: '외출', value: outingRemain),
                _MiniInfo(label: '연장', value: '${reservation.autoExtendCount}회'),
              ],
            ),
            const SizedBox(height: 10),
            Text('최근 이벤트: $lastEvent', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // 비콘 관리 좌석: BLE가 자동으로 자리비움 감지 → 수동 버튼 비활성
                // 비콘 미관리 좌석: 수동 토글 버튼 표시
                if (isBeaconManaged)
                  FilledButton.tonal(
                    onPressed: null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.bluetooth_searching, size: 14),
                        const SizedBox(width: 4),
                        Text(beaconDetected ? 'BLE 착석 감지 중' : 'BLE 미감지 (자리비움)'),
                      ],
                    ),
                  )
                else
                  FilledButton.tonal(
                    onPressed: onToggleBeacon,
                    child: Text(beaconDetected ? '자리비움 시작' : '원좌석 복귀'),
                  ),
                FilledButton.tonal(
                  onPressed: insideLibrary ? onStartOuting : onReturnFromOuting,
                  child: Text(insideLibrary ? '외출 인증' : '복귀 인증'),
                ),
                OutlinedButton(onPressed: onExtend, child: const Text('수동 연장')),
                OutlinedButton(onPressed: onCancel, child: const Text('반납')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room, required this.onTap});
  final ReadingRoom room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: const Color(0xFFEEF0FF), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.event_seat, color: Color(0xFF5B6FE8)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('총 ${room.totalSeats}석 · 좌석 선택', style: TextStyle(color: Colors.grey[600])),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileCardTab extends StatelessWidget {
  const _MobileCardTab({required this.userId, required this.userName});
  final String userId;
  final String userName;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: Colors.grey.shade200)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/gnu_logo.png', width: 180),
              const SizedBox(height: 20),
              QrImageView(data: userId, size: 180),
              const SizedBox(height: 12),
              Text(userName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(userId, style: const TextStyle(color: Colors.black54)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({required this.userId, required this.userName});
  final String userId;
  final String userName;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            Image.asset('assets/images/gnu_logo.png', width: 170),
            const SizedBox(height: 20),
            ListTile(leading: const Icon(Icons.person), title: Text(userName), subtitle: Text(userId)),
            const Spacer(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('로그아웃'),
              onTap: () => Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
    );
  }
}

class _MiniInfo extends StatelessWidget {
  const _MiniInfo({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
