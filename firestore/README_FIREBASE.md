# Firebase 연동 안내

이 프로젝트에는 Firebase 연동 코드가 포함되어 있습니다.
단, 실제 프로젝트 ID/API Key는 각자 Firebase 콘솔에서 만든 뒤 연결해야 합니다.

## 1. 패키지 설치
```bash
flutter pub get
```

## 2. Firebase 프로젝트 연결
가장 쉬운 방법은 FlutterFire CLI를 쓰는 것입니다.

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

위 명령을 실행하면 `lib/firebase_options.dart`가 실제 값으로 자동 교체됩니다.

## 3. Firestore 컬렉션 구조
- rooms: 열람실 정보
- users: 사용자 정보
- seats: 좌석 상태
- reservations: 사용자 예약 정보
- beacons: 비콘 최신 상태
- beacon_events: 비콘 감지 로그

## 4. 비콘 값 저장 방식
나중에 HMBS02 비콘을 붙이면 아래 함수를 호출하면 됩니다.

```dart
await FirebaseService.instance.updateBeaconSignal(
  userId: '20260001',
  roomName: '[중앙도서관] 새동지 1열람실 (2층)',
  seatNumber: 4,
  beaconId: 'BLE_A',
  detected: true,
  rssi: -58,
);
```

## 5. 현재 상태
현재 앱은 Firebase가 연결되지 않아도 로컬 MVP 모드로 실행됩니다.
Firebase 설정이 완료되면 예약/반납/연장/비콘값이 Firestore에 저장됩니다.
