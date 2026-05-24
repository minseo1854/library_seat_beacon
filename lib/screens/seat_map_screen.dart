import 'package:flutter/material.dart';

import '../models/reading_room.dart';
import '../models/reservation.dart';
import '../services/firebase_service.dart';

class SeatMapScreen extends StatefulWidget {
  const SeatMapScreen({
    super.key,
    required this.room,
    required this.userId,
    required this.userName,
  });

  final ReadingRoom room;
  final String userId;
  final String userName;

  @override
  State<SeatMapScreen> createState() => _SeatMapScreenState();
}

class _SeatMapScreenState extends State<SeatMapScreen> {
  static const Color _primaryBlue = Color(0xFF5B6FE8);
  static const double _seatSize = 36;
  static const double _gap = 3;

  // 새동지 1열람실 (2층) — 123 seats, 34 cols × 11 rows
  // 사용자가 보낸 기존 좌석배치도 그대로 유지
  static const List<List<int>> _saedungji1Layout = [
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 63, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 11],
    [120, 119, 0, 112, 111, 0, 104, 103, 0, 96, 95, 0, 88, 87, 0, 62, 0, 59, 58, 0, 53, 52, 0, 47, 46, 0, 41, 40, 0, 35, 34, 0, 0, 12],
    [121, 118, 0, 113, 110, 0, 105, 102, 0, 97, 94, 0, 89, 86, 0, 64, 0, 60, 57, 0, 54, 51, 0, 48, 45, 0, 42, 39, 0, 36, 33, 0, 0, 13],
    [122, 117, 0, 114, 109, 0, 106, 101, 0, 98, 93, 0, 90, 85, 0, 65, 0, 61, 56, 0, 55, 50, 0, 49, 44, 0, 43, 38, 0, 37, 32, 0, 0, 14],
    [123, 116, 0, 115, 108, 0, 107, 100, 0, 99, 92, 0, 91, 84, 0, 66, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 15],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 67, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 68, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 17],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 18],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19],
    [83, 82, 81, 80, 79, 78, 77, 76, 75, 74, 73, 72, 71, 70, 69, 0, 0, 31, 30, 29, 28, 27, 26, 25, 24, 23, 22, 21, 20, 0, 0, 0, 0, 0],
  ];

  // 2층 열람실 소통줄기 — 102 seats, 20 cols × 19 rows
  static const List<List<int>> _sotongLayout = [
    [1, 2, 3, 4, 0, 5, 6, 0, 7, 8, 9, 10, 11, 12, 13, 0, 90, 91, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 14, 0, 89, 92, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 15, 0, 88, 93, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16, 0, 87, 94, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 17, 0, 86, 95, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 18, 0, 85, 96, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 20, 0, 84, 97, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 21, 0, 83, 98, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 22, 0, 82, 99, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 23, 0, 81, 100, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 0, 80, 101, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 25, 0, 79, 102, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    [38, 37, 36, 35, 0, 34, 33, 0, 32, 31, 30, 29, 28, 27, 0, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    [39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58],
    [78, 77, 76, 75, 74, 73, 72, 71, 70, 69, 68, 67, 66, 65, 64, 63, 62, 61, 60, 59],
  ];

  Set<int> _reservedSeats = {};
  Reservation? _pendingReservation;
  bool _loading = true;

  List<List<int>> get _activeLayout {
    if (widget.room.name.contains('소통줄기')) return _sotongLayout;
    return _saedungji1Layout;
  }

  @override
  void initState() {
    super.initState();
    _loadReservedSeats();
  }

  Future<void> _loadReservedSeats() async {
    try {
      final snap = await FirebaseService.instance.db
          .collection('seats')
          .where('roomId', isEqualTo: widget.room.id)
          .where('status', whereIn: ['seated', 'away', 'outing'])
          .get();

      if (!mounted) return;
      setState(() {
        _reservedSeats = snap.docs
            .map((d) => (d.data()['seatNumber'] as num).toInt())
            .toSet();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _show('좌석 데이터 불러오기 실패: $e');
    }
  }

  Future<void> _onSeatTap(int seat) async {
    if (_reservedSeats.contains(seat)) {
      final cancel = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('$seat번 좌석'),
          content: const Text('예약을 취소하시겠습니까?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('아니오'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('취소', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );

      if (cancel == true) {
        try {
          await FirebaseService.instance.cancelReservation(
            userId: widget.userId,
            roomId: widget.room.id,
            roomName: widget.room.name,
            seatNumber: seat,
          );
          if (!mounted) return;
          setState(() {
            _reservedSeats.remove(seat);
            if (_pendingReservation?.seatNumber == seat) {
              _pendingReservation = null;
            }
          });
        } catch (e) {
          _show('예약 취소 실패: $e');
        }
      }
      return;
    }

    final now = DateTime.now();
    // 시연 기준 3분. 실제 서비스는 FirebaseService/정책에서 3시간으로 확장 가능.
    final expireAt = now.add(const Duration(minutes: 3));
    final startTime = _padTime(now.hour, now.minute);
    final endTime = _padTime(expireAt.hour, expireAt.minute);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$seat번 좌석 예약'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('예약하시겠습니까?'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF0FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.access_time, size: 16, color: Color(0xFF5B6FE8)),
                  const SizedBox(width: 6),
                  Text(
                    '$startTime ~ $endTime',
                    style: const TextStyle(
                      color: Color(0xFF5B6FE8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              '예약',
              style: TextStyle(color: Color(0xFF5B6FE8), fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await FirebaseService.instance.reserveSeat(
        userId: widget.userId,
        userName: widget.userName,
        roomId: widget.room.id,
        roomName: widget.room.name,
        seatNumber: seat,
        startAt: now,
        expireAt: expireAt,
      );

      if (!mounted) return;
      setState(() {
        _reservedSeats.add(seat);
        _pendingReservation = Reservation(
          reserverName: widget.userName,
          roomId: widget.room.id,
          roomName: widget.room.name,
          seatNumber: seat,
          startAt: now,
          expireAt: expireAt,
        );
      });
      _show('$seat번 좌석 예약이 완료됐습니다.');
    } catch (e) {
      _show('예약 실패: $e');
    }
  }

  String _padTime(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  void _show(String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // 앱바 뒤로가기 / 시스템 백 제스처 모두 예약 정보와 함께 반환
  void _popWithReservation() => Navigator.pop(context, _pendingReservation);

  @override
  Widget build(BuildContext context) {
    final layout = _activeLayout;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _popWithReservation();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: _primaryBlue,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _popWithReservation,
          ),
          title: Text(
            widget.room.name,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          elevation: 0,
        ),
        body: Column(
          children: [
            _Legend(),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: InteractiveViewer(
                constrained: false,
                boundaryMargin: const EdgeInsets.all(40),
                minScale: 0.4,
                maxScale: 3.0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: layout.map((row) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: _gap),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: row.map((seat) {
                            if (seat == 0) {
                              return const SizedBox(
                                width: _seatSize + _gap,
                                height: _seatSize,
                              );
                            }
                            return Padding(
                              padding: const EdgeInsets.only(right: _gap),
                              child: _SeatButton(
                                number: seat,
                                isReserved: _reservedSeats.contains(seat),
                                onTap: () => _onSeatTap(seat),
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: 0,
          onTap: (i) {
            if (i == 0) _popWithReservation();
          },
          selectedItemColor: _primaryBlue,
          unselectedItemColor: Colors.grey,
          backgroundColor: Colors.white,
          elevation: 8,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: '홈',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.credit_card_outlined),
              label: '모바일 이용증',
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.small(
          onPressed: () {},
          backgroundColor: Colors.white,
          foregroundColor: Colors.grey,
          elevation: 2,
          child: const Text('?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _LegendItem(color: const Color(0xFF5B6FE8), textColor: Colors.white, label: '사용 가능'),
          const SizedBox(width: 20),
          _LegendItem(color: const Color(0xFFE05050), textColor: Colors.white, label: '예약됨'),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.textColor, required this.label});
  final Color color;
  final Color textColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ],
    );
  }
}

class _SeatButton extends StatelessWidget {
  const _SeatButton({required this.number, required this.isReserved, required this.onTap});
  final int number;
  final bool isReserved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fontSize = number >= 100 ? 9.0 : (number >= 10 ? 10.5 : 12.0);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: isReserved ? const Color(0xFFE05050) : const Color(0xFF5B6FE8),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isReserved ? const Color(0xFFB03030) : const Color(0xFF4050C0),
            width: 0.5,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          '$number',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
