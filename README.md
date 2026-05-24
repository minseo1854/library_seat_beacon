# GNU 도서관 좌석 관리 MVP - Firebase 강제 연동 버전

이 버전은 Firebase 저장이 성공해야만 로그인 이후 화면으로 이동합니다.
로컬 모드로 우회하지 않습니다.

## 실행

```bash
flutter clean
flutter pub get
flutter run -d chrome
```

## Firebase 확인

1. Firestore Database > 규칙
2. 개발/발표 테스트 중에는 아래 규칙 사용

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

3. 로그인 화면에서 이용자번호 입력 후 확인
4. Firestore Database > 데이터에서 아래 컬렉션 확인
   - test
   - users
   - rooms
   - seats
   - reservations
   - beacon_events
   - beacons
   - attendance_logs

## 주요 동작

- 로그인: test/users 저장 성공 시에만 홈 이동
- 열람실 진입: rooms 동기화
- 좌석 예약: seats/reservations 저장
- 자리비움/복귀: beacon_events/beacons/seats 저장
- 외출/복귀: attendance_logs/seats/reservations 저장
- 관리자 화면: Firestore 실시간 스트림 조회
