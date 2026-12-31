# Uranus School Mobile

학교 시간표 서비스 Uranus School의 모바일 앱입니다. 학생용 앱과 교사용 앱이 있습니다.

## 구성

| 위치 | 내용 |
|---|---|
| `apps/student` | 학생용 앱 |
| `apps/teacher` | 교사와 학교 관리자가 쓰는 앱 |
| `packages/shared` | 두 앱이 함께 쓰는 디자인, 시간표와 공지, 서버 연결, 푸시 알림 |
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

버전 태그를 올리면 GitHub Actions(`release.yml`)가 서명한 APK 두 개를 만들어 GitHub Release의 초안에 올립니다. 초안을 확인하고 게시하면 사람들이 받을 수 있습니다.

1. 두 앱의 `pubspec.yaml`에서 `version`을 올려 `main`에 병합합니다. 태그와 다르면 빌드가 멈춥니다.
2. `main`에서 태그를 올립니다.

   ```powershell
   git tag v0.1.0; git push origin v0.1.0
   ```

3. GitHub의 Releases에서 초안을 확인하고 게시합니다.

- 서버 주소는 앱 안에 들어가며 `release.yml`의 `URANUS_API_URL`로 정합니다. `https://`만 쓸 수 있고, 정하지 않으면 앱이 켜지지 않습니다.
- 앱의 빌드 번호는 작업이 실행된 횟수입니다. 새로 만든 APK의 번호가 늘 더 커서 이미 설치한 앱 위에 설치할 수 있습니다.
- APK로 설치한 앱은 저절로 업데이트되지 않습니다. 새 APK를 받아 그 위에 설치합니다.

### 서명 키

- 서명 키(별칭 `uranus`)와 비밀번호는 저장소의 비밀 값 `ANDROID_KEYSTORE`(Base64)와 `ANDROID_KEYSTORE_PASSWORD`에 있습니다. 저장소에는 넣지 않습니다.
- 서명 키를 잃어버리거나 바꾸면 이미 설치한 앱을 업데이트할 수 없습니다. 저장소 밖의 안전한 곳에도 보관합니다.
- 이 컴퓨터에서 `flutter build apk --release`로 만들면 개발용 키로 서명합니다. 환경 변수 `URANUS_KEYSTORE`(파일 위치)와 `URANUS_KEYSTORE_PASSWORD`가 있으면 그 키를 씁니다.

## 학생용 앱

- 이름이나 학번을 받지 않습니다. 학교 코드, 반, 고른 과목, 마지막으로 받은 시간표와 공지, 읽은 공지는 휴대폰에만 저장합니다. '바꾸기'의 '저장한 내용 지우기'로 모두 지울 수 있고, Google 계정에 백업하지 않습니다.
- 앱으로 돌아올 때와 5분마다 바뀐 것이 있는지 확인합니다. 연결이 끊기면 마지막으로 받은 내용을 보여주고, 30초마다 다시 연결합니다.

## 교사용 앱

- 내 시간표, 학교 시간표, 교체·신청, 공지를 씁니다. 관리자는 교체, 대강, 보강을 승인하고 공지를 고정할 수 있습니다. 시간표 편성, 대강과 보강의 직접 입력, 수업 삭제, 학교 설정은 PC의 교사용 앱에서만 합니다.
- 로그인은 30일 유지합니다. 갱신 토큰은 휴대폰의 보안 저장소(Android Keystore, iOS Keychain)에 암호화해 둡니다. 갱신 토큰은 한 번만 쓸 수 있으므로 토큰을 바꾸는 일은 `TeacherApi`에서 한 번에 하나씩만 합니다.
- 마지막으로 받은 시간표와 공지를 저장해, 연결이 끊긴 채 켜도 보여줍니다. 교체 요청은 지난 내용으로 답하지 않도록 저장하지 않습니다. 로그아웃하거나 로그인이 끝나면 저장한 내용을 지우고, 학교 코드와 읽은 공지의 표시만 남깁니다.

## 푸시 알림

- Firebase Cloud Messaging을 씁니다. Firebase 콘솔에서 받은 `google-services.json`을 `apps/student/android/app`과 `apps/teacher/android/app`에 넣습니다. 이 파일은 비밀이 아니어서 저장소에 올립니다. 없으면 푸시 알림만 꺼진 채로 동작하고, 앱에는 알림 설정이 보이지 않습니다.
- 학생은 반을 고른 뒤, 교사는 로그인한 뒤 한 번만 알림을 허용할지 묻습니다. 허용하기 전에는 기기를 등록하지 않습니다.
- 기기의 주소는 Firebase 설치 ID입니다. 앱을 켤 때마다 서버에 다시 등록하고, 알림을 모두 끄거나 저장한 내용을 지우거나 로그아웃하면 서버와 Firebase의 등록을 지웁니다. 연결이 끊겨 하지 못했으면 앱으로 돌아올 때 다시 합니다.
- 문장과 눌렀을 때 열 곳(`open`)은 서버가 정합니다. 앱을 보고 있을 때 오면 화면을 새로 고치고 제목만 보여줍니다.
- 테스트에서는 `FakePush`를 씁니다. iOS는 Apple 개발자 계정의 APNs 키가 필요하며 아직 확인하지 않았습니다.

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
