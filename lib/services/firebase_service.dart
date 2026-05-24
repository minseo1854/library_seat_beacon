import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../config/beacon_config.dart';
import '../firebase_options.dart';
import '../models/reading_room.dart';
import '../models/reservation.dart';

class FirebaseService {
  FirebaseService._();
  static final FirebaseService instance = FirebaseService._();

  bool enabled = false;
  FirebaseFirestore? _db;

  FirebaseFirestore get db {
    final database = _db;
    if (database == null) {
      throw StateError('Firebase가 초기화되지 않았습니다.');
    }
    return database;
  }

  Future<void> initialize() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    _db = FirebaseFirestore.instance;
    enabled = true;
    debugPrint('Firebase 연결 성공');
  }

  void _ensureReady() {
    if (!enabled || _db == null) {
      throw StateError('Firebase가 연결되지 않았습니다. firebase_options.dart와 Firebase 초기화를 확인하세요.');
    }
  }

  String seatDocId(String roomId, int seatNumber) => '${roomId}_S$seatNumber';

  // 소통줄기 1~6번은 E7 비콘 1개로 커버. 나머지 열람실은 기존 테이블 단위 ID 사용.
  String beaconIdForSeat(String roomId, int seatNumber) {
    if (roomId == BeaconConfig.sotongRoomId &&
        BeaconConfig.coveredSeats.contains(seatNumber)) {
      return BeaconConfig.sotongBeaconId;
    }
    final table = ((seatNumber - 1) ~/ 6) + 1;
    return 'HMBS02_T$table';
  }

  Future<void> testConnection(String userId) async {
    _ensureReady();
    await db.collection('test').add({
      'message': 'firebase connected',
      'userId': userId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> seedRooms(List<ReadingRoom> rooms) async {
    _ensureReady();
    final batch = db.batch();
    for (final room in rooms) {
      batch.set(db.collection('rooms').doc(room.id), {
        'roomId': room.id,
        'roomName': room.name,
        'totalSeats': room.totalSeats,
        'availableSeats': room.availableSeats,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await batch.commit();
  }

  Future<void> upsertUser({
    required String userId,
    required String userName,
    bool insideLibrary = true,
  }) async {
    _ensureReady();
    await db.collection('users').doc(userId).set({
      'userId': userId,
      'userName': userName,
      'insideLibrary': insideLibrary,
      'lastSeenAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> logAttendance({
    required String userId,
    required String type,
    int? seatNumber,
    String? roomId,
    String? roomName,
  }) async {
    _ensureReady();
    await db.collection('attendance_logs').add({
      'userId': userId,
      'type': type,
      'seatNumber': seatNumber,
      'roomId': roomId,
      'roomName': roomName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> reserveSeat({
    required String userId,
    required String userName,
    required String roomId,
    required String roomName,
    required int seatNumber,
    required DateTime startAt,
    required DateTime expireAt,
  }) async {
    _ensureReady();
    final beaconId = beaconIdForSeat(roomId, seatNumber);
    final seatRef = db.collection('seats').doc(seatDocId(roomId, seatNumber));
    final reservationRef = db.collection('reservations').doc('${userId}_active');

    await db.runTransaction((transaction) async {
      final snap = await transaction.get(seatRef);
      final status = snap.data()?['status'];
      if (snap.exists && status != null && status != 'available' && status != 'released') {
        throw Exception('이미 사용 중인 좌석입니다.');
      }
      transaction.set(seatRef, {
        'roomId': roomId,
        'roomName': roomName,
        'seatNumber': seatNumber,
        'beaconId': beaconId,
        'status': 'seated',
        'assignedUserId': userId,
        'assignedUserName': userName,
        'sessionStartedAt': Timestamp.fromDate(startAt),
        'expireAt': Timestamp.fromDate(expireAt),
        'lastBeaconSeenAt': Timestamp.fromDate(startAt),
        'awayStartedAt': null,
        'outingStartedAt': null,
        'autoExtendCount': 0,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      transaction.set(reservationRef, {
        'userId': userId,
        'userName': userName,
        'roomId': roomId,
        'roomName': roomName,
        'seatNumber': seatNumber,
        'beaconId': beaconId,
        'status': 'seated',
        'startAt': Timestamp.fromDate(startAt),
        'expireAt': Timestamp.fromDate(expireAt),
        'autoExtendCount': 0,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  Future<void> cancelReservation({
    required String userId,
    required String roomId,
    required String roomName,
    required int seatNumber,
    String reason = 'manual_cancel',
  }) async {
    _ensureReady();
    final seatRef = db.collection('seats').doc(seatDocId(roomId, seatNumber));
    final reservationRef = db.collection('reservations').doc('${userId}_active');
    final batch = db.batch();
    batch.set(seatRef, {
      'status': 'available',
      'assignedUserId': null,
      'assignedUserName': null,
      'releaseReason': reason,
      'releasedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(reservationRef, {
      'status': 'released',
      'releaseReason': reason,
      'releasedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  Future<void> extendReservation({
    required String userId,
    required String roomId,
    required int seatNumber,
    required DateTime newExpireAt,
  }) async {
    _ensureReady();
    final seatRef = db.collection('seats').doc(seatDocId(roomId, seatNumber));
    final reservationRef = db.collection('reservations').doc('${userId}_active');
    final batch = db.batch();
    batch.set(seatRef, {
      'status': 'seated',
      'expireAt': Timestamp.fromDate(newExpireAt),
      'autoExtendCount': FieldValue.increment(1),
      'lastBeaconSeenAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(reservationRef, {
      'status': 'seated',
      'expireAt': Timestamp.fromDate(newExpireAt),
      'autoExtendCount': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  Future<void> updateBeaconSignal({
    required String userId,
    required String roomId,
    required String roomName,
    required int seatNumber,
    required String beaconId,
    required bool detected,
    int? rssi,
  }) async {
    _ensureReady();
    final seatRef = db.collection('seats').doc(seatDocId(roomId, seatNumber));
    final batch = db.batch();
    batch.set(db.collection('beacons').doc(beaconId), {
      'beaconId': beaconId,
      'lastUserId': userId,
      'lastSeatNumber': seatNumber,
      'detected': detected,
      'rssi': rssi,
      'lastDetectedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(db.collection('beacon_events').doc(), {
      'userId': userId,
      'roomId': roomId,
      'roomName': roomName,
      'seatNumber': seatNumber,
      'beaconId': beaconId,
      'detected': detected,
      'rssi': rssi,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(seatRef, {
      'status': detected ? 'seated' : 'away',
      'lastBeaconSeenAt': detected ? FieldValue.serverTimestamp() : null,
      'awayStartedAt': detected ? null : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  Future<void> updateGateStatus({
    required String userId,
    required String roomId,
    required String roomName,
    required int seatNumber,
    required bool insideLibrary,
  }) async {
    _ensureReady();
    final status = insideLibrary ? 'seated' : 'outing';
    final seatRef = db.collection('seats').doc(seatDocId(roomId, seatNumber));
    final reservationRef = db.collection('reservations').doc('${userId}_active');
    final batch = db.batch();
    batch.set(seatRef, {
      'status': status,
      'outingStartedAt': insideLibrary ? null : FieldValue.serverTimestamp(),
      'lastEntryAt': insideLibrary ? FieldValue.serverTimestamp() : null,
      'lastExitAt': insideLibrary ? null : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(reservationRef, {
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(db.collection('attendance_logs').doc(), {
      'userId': userId,
      'roomId': roomId,
      'roomName': roomName,
      'seatNumber': seatNumber,
      'type': insideLibrary ? 'entry' : 'outing',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchSeats({String? roomId}) {
    Query<Map<String, dynamic>> query = db.collection('seats');
    if (roomId != null) query = query.where('roomId', isEqualTo: roomId);
    return query.snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchBeaconEvents() {
    return db.collection('beacon_events').orderBy('createdAt', descending: true).limit(20).snapshots();
  }

  Reservation? reservationFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null || data['status'] == 'released') return null;
    return Reservation(
      reserverName: data['userName'] ?? '-',
      roomId: data['roomId'] ?? '',
      roomName: data['roomName'] ?? '',
      seatNumber: data['seatNumber'] ?? 0,
      startAt: (data['startAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expireAt: (data['expireAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] ?? 'seated',
      autoExtendCount: data['autoExtendCount'] ?? 0,
    );
  }
}
