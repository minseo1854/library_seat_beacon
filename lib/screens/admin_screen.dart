import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/firebase_service.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key, this.roomId});
  final String? roomId;

  @override
  Widget build(BuildContext context) {
    if (!FirebaseService.instance.enabled) {
      return const Center(child: Text('Firebase 미연결 상태입니다.'));
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            labelColor: Color(0xFF5B6FE8),
            tabs: [
              Tab(text: '좌석 상태'),
              Tab(text: '비콘 이벤트'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _SeatStatusList(roomId: roomId),
                const _BeaconEventList(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeatStatusList extends StatelessWidget {
  const _SeatStatusList({this.roomId});
  final String? roomId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseService.instance.watchSeats(roomId: roomId),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('오류: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs.toList()..sort((a, b) => ((a.data()['seatNumber'] ?? 0) as num).compareTo((b.data()['seatNumber'] ?? 0) as num));
        if (docs.isEmpty) return const Center(child: Text('아직 저장된 좌석 데이터가 없습니다.'));
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final status = data['status'] ?? '-';
            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
              child: ListTile(
                title: Text('${data['seatNumber']}번 · ${data['roomName'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('사용자: ${data['assignedUserId'] ?? '-'} / 비콘: ${data['beaconId'] ?? '-'}'),
                trailing: _StatusBadge(status: status),
              ),
            );
          },
        );
      },
    );
  }
}

class _BeaconEventList extends StatelessWidget {
  const _BeaconEventList();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseService.instance.watchBeaconEvents(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('오류: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs.toList();
        if (docs.isEmpty) return const Center(child: Text('아직 비콘 이벤트가 없습니다.'));
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final data = docs[index].data();
            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
              child: ListTile(
                leading: Icon(data['detected'] == true ? Icons.bluetooth_connected : Icons.bluetooth_disabled, color: const Color(0xFF5B6FE8)),
                title: Text('${data['beaconId']} · ${data['seatNumber']}번'),
                subtitle: Text('detected: ${data['detected']} / rssi: ${data['rssi'] ?? '-'}'),
              ),
            );
          },
        );
      },
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'seated' => const Color(0xFF5B6FE8),
      'away' => Colors.orange,
      'outing' => Colors.purple,
      'available' => Colors.green,
      _ => Colors.grey,
    };
    final label = switch (status) {
      'seated' => '착석',
      'away' => '자리비움',
      'outing' => '외출',
      'available' => '빈자리',
      _ => status,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
    );
  }
}
