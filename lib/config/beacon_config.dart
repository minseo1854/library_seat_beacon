// 현승코리아 E7 비콘 설정 (비콘매니저 앱으로 확인한 실제값)
class BeaconConfig {
  BeaconConfig._();

  // ── E7 비콘 식별값 ──────────────────────────────────────────────────
  // iBeacon UUID (비콘매니저 앱 확인값)
  static const String e7Uuid = 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0';

  // Major / Minor (비콘매니저 앱 확인값)
  static const int e7Major = 40011;
  static const int e7Minor = 56411;

  // Android BLE 필터용 MAC 주소 (비콘매니저 앱 확인값)
  static const String e7Mac = 'C3:00:00:3F:45:70';

  // ── 신호 강도 설정 (Hysteresis) ────────────────────────────────────
  // 미감지 → 감지 전환 기준 (착석 진입): 이 값 이상이면 "착석 범위 내"
  static const int rssiThreshold = -60; // dBm

  // 감지 → 미감지 전환 기준 (이탈): 이미 착석 중일 때 이 값 미만이면 miss로 처리.
  // rssiThreshold 보다 낮게 설정해야 서서히 이탈 시 flapping이 방지됨.
  static const int rssiDepartureThreshold = -85; // dBm

  // ── 상태 전환 알고리즘 상수 ─────────────────────────────────────────
  // 연속 N회 미감지 시 자리비움으로 전환 (착석 → 자리비움: BLE 연속 2회 미감지)
  static const int consecutiveMissesForAway = 2;

  // 감지 체크 주기 (이 주기마다 비콘이 보였는지 확인)
  static const Duration scanCheckInterval = Duration(seconds: 2);

  // 이 시간 동안 비콘 패킷이 없으면 해당 체크를 "miss"로 처리
  static const Duration beaconDetectTimeout = Duration(seconds: 4);

  // ── 앱 내부 식별자 (Firestore beaconId 필드에 저장됨) ──────────────
  static const String sotongBeaconId = 'E7_SOTONG_S1_S6';

  // ── 이 비콘이 커버하는 열람실·좌석 ──────────────────────────────────
  static const String sotongRoomId = 'room_sotong';
  static const Set<int> coveredSeats = {1, 2, 3, 4, 5, 6};
}
