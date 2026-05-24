# GNU 도서관 좌석관리 Firebase MVP

## 실행
```bash
flutter clean
flutter pub get
flutter run -d chrome
```

## Firebase 연결
압축 해제 후 Firebase 설정이 안 되어 있거나 `firebase_options.dart`가 자리표시자라면 아래 명령을 다시 실행하세요.

```bash
C:\Users\강도원\AppData\Local\Pub\Cache\bin\flutterfire.bat configure --project=libraryseat-7b8e3
```

## Firestore 규칙(발표/테스트용)
Firebase Console > Firestore Database > 규칙에 아래 내용을 넣고 `게시`하세요.

```js
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read, write: if true;
    }
  }
}
```

## Firestore에 저장되는 컬렉션
- `test`: 로그인/Firebase 연결 테스트
- `users`: 사용자 정보
- `rooms`: 열람실 정보
- `seats`: 좌석 상태
- `reservations`: 사용자별 현재 예약
- `beacons`: 비콘 최신 상태
- `beacon_events`: 비콘 감지 이벤트 로그
- `attendance_logs`: 입실/외출/복귀 로그

## 시연 시간 정책
- 기본 배정: 실제 3시간 → 시연 3분
- 자리비움: 실제 30분 → 시연 30초
- 외출: 실제 1시간 → 시연 60초
- 자동연장: 실제 만료 10분 전 → 시연 만료 10초 전

## 시연 순서
1. 로그인 화면에서 이용자번호 입력 후 확인
2. Firestore `test`, `users`, `rooms` 생성 확인
3. 열람실 선택 후 좌석 예약
4. Firestore `seats`, `reservations` 생성 확인
5. 홈 화면에서 `자리비움 시작` 클릭 → `beacon_events` 생성 및 `seats.status=away`
6. `원좌석 복귀` 클릭 → `seats.status=seated`
7. `외출 인증` 클릭 → `attendance_logs` 생성 및 `seats.status=outing`
8. 하단 관리자 탭에서 실시간 좌석 상태 확인
