# Uranus School Mobile

학교 시간표 서비스 Uranus School의 모바일 앱입니다. 학생용 앱과 교사용 앱이 있으며, 푸시 알림을 추가할 예정입니다.

## 구성

| 위치 | 내용 |
|---|---|
| `apps/student` | 학생용 앱 |
| `apps/teacher` | 교사와 학교 관리자가 쓰는 앱 |
| `packages/shared` | 두 앱이 함께 쓰는 디자인, 시간표와 공지, 서버 연결 |
| `tool/icons.py` | 앱 아이콘을 만드는 스크립트. Python과 Pillow가 필요합니다 |

- Flutter 3.50.4, Dart 3.14.4. 저장소 하나에서 pub workspace로 함께 관리합니다.
- Android 7.0(API 24) 이상에서 씁니다. iOS는 코드를 함께 쓰지만 Mac이 없어 아직 빌드하거나 확인하지 않았습니다.

## 실행

Flutter 3.50.4, Android SDK 36, JDK 25가 필요합니다. `Uranus-School-Server`를 먼저 실행하고 에뮬레이터를 켭니다.

```powershell
flutter pub get
cd apps/student   # 교사용은 apps/teacher
flutter run
```

개발할 때는 에뮬레이터에서 이 컴퓨터를 가리키는 `http://10.0.2.2:8080`이 기본 서버입니다. 다른 주소는 `--dart-define=URANUS_API_URL=주소`로 정합니다.

## 배포

서버 주소가 앱 안에 들어가므로 반드시 정해야 합니다. `https://`만 쓸 수 있고, 정하지 않으면 앱이 켜지지 않습니다.

```powershell
flutter build appbundle --dart-define=URANUS_API_URL=https://서버주소
```

스토어에 올리려면 서명 키가 필요합니다. 지금은 개발용 키로 서명합니다. 서명 키와 비밀번호는 저장소에 넣지 않습니다.

## 학생용 앱

- 이름이나 학번을 받지 않습니다. 학교 코드, 반, 고른 과목, 마지막으로 받은 시간표와 공지, 읽은 공지는 휴대폰에만 저장합니다. '바꾸기'의 '저장한 내용 지우기'로 모두 지울 수 있고, Google 계정에 백업하지 않습니다.
- 앱으로 돌아올 때와 5분마다 바뀐 것이 있는지 확인합니다. 연결이 끊기면 마지막으로 받은 내용을 보여주고, 30초마다 다시 연결합니다.

## 교사용 앱

- 내 시간표, 학교 시간표, 교체·신청, 공지를 씁니다. 관리자는 교체, 대강, 보강을 승인하고 공지를 고정할 수 있습니다. 시간표 편성, 대강과 보강의 직접 입력, 수업 삭제, 학교 설정은 PC의 교사용 앱에서만 합니다.
- 로그인은 30일 유지합니다. 갱신 토큰은 휴대폰의 보안 저장소(Android Keystore, iOS Keychain)에 암호화해 둡니다. 갱신 토큰은 한 번만 쓸 수 있으므로 토큰을 바꾸는 일은 `TeacherApi`에서 한 번에 하나씩만 합니다.
- 마지막으로 받은 시간표와 공지를 저장해, 연결이 끊긴 채 켜도 보여줍니다. 교체 요청은 지난 내용으로 답하지 않도록 저장하지 않습니다. 로그아웃하거나 로그인이 끝나면 저장한 내용을 지우고, 학교 코드와 읽은 공지의 표시만 남깁니다.

## 검사

```powershell
dart format --output=none --set-exit-if-changed apps/student/lib apps/student/test apps/teacher/lib apps/teacher/test packages
dart analyze
cd packages/shared; flutter test
cd apps/student; flutter test
cd apps/teacher; flutter test
```

## 디자인

- 웹의 휴대폰 화면과 같은 Turquoise 모양입니다. SEED는 웹용이라 부품을 `packages/shared/lib/src/design`에 직접 만들었습니다. 색과 글자의 이름과 값은 PC·웹과 같습니다.
- Flutter는 한글을 낱말 중간에서도 줄바꿈합니다. 짧은 글은 `Text` 대신 `Words`를 써서 낱말 단위로 바꿉니다.
- 글자를 두 배로 키워도 넘치지 않아야 합니다.
- 디자인과 글꼴의 라이선스는 `packages/shared/licenses`에 있고, 앱의 '바꾸기' → '라이선스'에서 볼 수 있습니다.
