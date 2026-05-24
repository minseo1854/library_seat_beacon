class Reservation {
  final String reserverName;
  final String roomId;
  final String roomName;
  final int seatNumber;
  final DateTime startAt;
  final DateTime expireAt;
  final String status;
  final int autoExtendCount;

  const Reservation({
    required this.reserverName,
    required this.roomId,
    required this.roomName,
    required this.seatNumber,
    required this.startAt,
    required this.expireAt,
    this.status = 'seated',
    this.autoExtendCount = 0,
  });

  String get startTime => _hhmm(startAt);
  String get endTime => _hhmm(expireAt);
  bool get isExtended => autoExtendCount > 0;

  Reservation copyWith({
    DateTime? expireAt,
    String? status,
    int? autoExtendCount,
  }) {
    return Reservation(
      reserverName: reserverName,
      roomId: roomId,
      roomName: roomName,
      seatNumber: seatNumber,
      startAt: startAt,
      expireAt: expireAt ?? this.expireAt,
      status: status ?? this.status,
      autoExtendCount: autoExtendCount ?? this.autoExtendCount,
    );
  }

  static String _hhmm(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}
