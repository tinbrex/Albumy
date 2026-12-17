# albumy

가족 사진을 날짜, 장소, 구성원, 앨범 스토리로 관리하고 **컴퓨터에서 앱 없이 날짜별로 열어 보는** 오프라인 사진 보관 앱입니다.

| 설정 | 값 |
|---|---|
| 앱 이름 / 프로젝트 | albumy |
| Android application ID | com.tinbrex.albumy |
| iOS bundle ID | com.tinbrex.albumy |
| Flutter | GitHub Actions에서 최신 stable 설치 |
| 상태 관리 | ChangeNotifier + provider |
| 저장 | shared_preferences (메타데이터), 앱 전용 영구 파일 (사진) |
| 지원 | Android 7.0(API 24) 이상, iOS/iPadOS 15 이상을 최소 목표로 설정 (최신 Flutter가 더 높은 최소 버전을 요구하면 그 버전 적용) |
| 빌드 | Android APK 및 iOS unsigned IPA, 하나의 GitHub Actions 워크플로 |

## 처음 사용하는 방법

1. **사진 가져오기**에서 기기 앨범 사진을 선택합니다. iCloud 등에만 있는 원본은 OS가 내려받아야 할 수 있습니다.
2. 앨범에서 촬영 날짜별로 사진을 확인합니다. 사진을 누르면 날짜·장소·구성원·메모·즐겨찾기를 수정할 수 있습니다.
3. 사진 목록의 **선택** 버튼 또는 길게 누르기로 일괄 분류, 스토리 생성, 내보내기를 할 수 있습니다. 기본 사진 앱 파일은 삭제하지 않습니다.
4. **스토리** 탭에서 제목/설명/사진 순서를 편집합니다.
5. **내보내기** 탭에서 전체, 날짜 범위, 선택한 사진 또는 스토리를 골라 ZIP을 생성합니다.

### ZIP 파일 예시 (압축을 먼저 풀어 주세요)

```text
albumy_2026-12-17_163025_a1b2c3d4.zip
├── 2025/
│   └── 08/
│       └── 2025-08-12/
│           └── 20250812_132000_0001.heic
├── 2026/
│   └── 12/
│       └── 2026-12-17/
│           ├── 20261217_103025_0001.jpg
│           └── 20261217_103025_0002.jpg
├── previews/                     # HTML 미리보기 JPEG (가져오기 성공 시)
├── photo_index.csv              # Excel 및 다른 스프레드시트용 UTF-8 BOM
├── albumy_metadata.json         # 원본 경로, 날짜, 장소, 구성원, 메모, 스토리
├── album_story.html             # 브라우저에서 오프라인 열람
└── README.txt
```

원래 파일명은 CSV와 JSON에 남습니다. 사진은 다시 인코딩하지 않고 제공받은 원본 파일의 바이트를 그대로 내보냅니다. 일부 OS 또는 사진 제공자의 경우 개인정보가 제거된 사본, 접근 권한에 따른 제한, 클라우드 원본 다운로드 실패 등이 발생할 수 있습니다. HEIC/RAW는 컴퓨터에 해당 포맷을 지원하는 앱이나 코덱이 필요할 수 있습니다. Live Photo는 **정지 이미지**만 관리하며 동영상은 관리하지 않습니다.

날짜는 기기 사진 보관함의 촬영 시각을 기준으로 합니다. 날짜가 없거나 비정상인 경우 가져온 시각으로 저장하고 사진 정보에서 확인·수정할 수 있습니다. 카메라로 바로 촬영하면 촬영 후 복귀한 시각을 사용합니다. 날짜와 분류를 수정해도 원본 EXIF는 수정하지 않습니다. 장소와 가족 구성원은 직접 지정하고 자동 얼굴 인식 및 GPS 자동 분류는 제공하지 않습니다.

### Windows / Mac으로 복사하기

- **iPhone/iPad:** ZIP을 만든 뒤 **파일 저장·공유**에서 파일 앱, AirDrop, iCloud Drive 등 사용 가능한 공유 옵션을 선택합니다. 연결된 Mac Finder/Windows Apple Devices의 파일 공유에서 albumy 앱 내부 Documents의 `albumy_exports` 폴더를 복사하는 방법도 사용할 수 있습니다.
- **Android:** **파일로 저장**을 눌러 시스템 파일 선택창에서 다운로드 등 원하는 위치를 지정합니다. USB 파일 전송으로 ZIP을 복사하거나 공유 메뉴를 사용합니다.
- 컴퓨터에서 압축을 풀고 날짜 폴더를 열거나 `album_story.html`을 브라우저로 엽니다. 사진/CSV/JSON은 albumy 설치 없이 확인 가능합니다.

**주의:** ZIP 안의 사진은 위치, 촬영 정보 등 개인정보를 포함할 수 있고 ZIP 자체에 암호나 암호화는 적용되지 않습니다. 공유할 때 주의하세요. 원본과 ZIP 생성에는 추가 저장공간이 필요합니다. 큰 사진 보관함은 월별/연도별로 분할하는 것을 권장합니다. 앱을 삭제하면 내부 사진과 앱 내부 ZIP이 사라질 수 있으므로 반드시 외부에 백업하세요. ZIP을 albumy로 자동 복원하는 기능은 이 버전에는 없습니다.

## GitHub Actions만으로 빌드 (PC에 Flutter 설치 불필요)

1. 이 ZIP의 `albumy` 폴더를 압축 해제합니다.
2. GitHub에 새 저장소 `albumy`를 만들거나 기존 비어 있는 저장소를 사용합니다.
3. **albumy 폴더 안의 전체 내용**을 저장소 최상위에 커밋하고 push 합니다. 숨김 폴더 `.github/workflows/build.yml`이 반드시 포함되어야 합니다. GitHub Desktop 또는 Git을 사용해 올려도 됩니다.
4. 저장소의 **Actions → Build albumy Android + iOS** 메뉴를 엽니다. Push할 때 자동 실행됩니다. 수동으로는 **Run workflow**를 누릅니다 (워크플로가 기본 브랜치에 있어야 수동 실행 가능).
5. 완료된 실행에서 Artifacts를 내려받습니다.

| Artifact | 내부 파일 |
|---|---|
| albumy-android-apk | albumy.apk |
| albumy-ios-unsigned-ipa | albumy-unsigned.ipa |

APK는 별도 서명 설정이 없으면 테스트용 디버그 키로 서명된 release APK가 생성됩니다. iOS 산출물은 `flutter build ios --release --no-codesign`으로 생성한 Runner.app을 Payload/에 넣어 패키징한 **미서명 IPA**입니다. 이것은 즉시 설치 가능한 파일이 아니며 iPhone/iPad에 설치하려면 유효한 Apple 서명이 필요합니다.

### Android 동일 서명으로 업그레이드

**중요:** GitHub 호스팅 러너의 임시 테스트용 서명 키는 빌드마다 달라질 수 있습니다. 동일 패키지의 이전 버전 위에 설치하려면 처음부터 동일한 Android 키스토어를 사용하세요. 서명 불일치로 기존 앱을 제거하면 앱 데이터도 사라질 수 있으므로 제거 전 ZIP을 외부에 복사해야 합니다.

개인 키는 저장소에 커밋하지 말고 GitHub Settings → Secrets and variables → Actions → Repository secrets에 아래 네 개를 등록하세요.

- `ANDROID_KEYSTORE_BASE64`: JKS/PKCS12 키스토어 파일을 base64 인코딩한 값
- `ANDROID_KEYSTORE_PASSWORD`: 키스토어 비밀번호
- `ANDROID_KEY_ALIAS`: 키 별칭
- `ANDROID_KEY_PASSWORD`: 키 비밀번호

비밀 값이 모두 제공되면 CI가 임시 폴더에서 키를 읽어 release 서명을 구성합니다.

## 프로젝트 구성

- `lib/models.dart`: 날짜, 사진, 스토리, 내보내기 파일명
- `lib/store.dart`: ChangeNotifier, shared_preferences, 사진 영구 복사
- `lib/gallery_picker.dart`: photo_manager 기반 사진 선택 (제한된 권한 포함)
- `lib/photo_screen.dart`: 분류와 상세 편집
- `lib/story_screen.dart`: 스토리 작성 및 순서 조정
- `lib/exporter.dart`: 별도 isolate에서 날짜별 ZIP 및 CSV/JSON/HTML 생성
- `lib/export_screen.dart`: 범위 선택, ZIP 생성, 파일 공유
- `platform/android/MainActivity.kt`: Android Storage Access Framework 저장
- `scripts/bootstrap.sh`: CI에서 최신 Flutter 플랫폼 템플릿 생성, 권한 및 아이콘 적용
- `scripts/configure_platforms.py`: 자동 Info.plist, AndroidManifest, Gradle, ProGuard 설정
- `assets/icon.png`: 원본 1024×1024 가족 앨범 아이콘
- `test/export_test.dart`: 날짜별 경로, CSV, ZIP 내용, 누락 원본 테스트

### 권한 / 안정성

iOS: Camera, Photo Library 읽기 설명을 빌드 시 자동 삽입합니다. 사진 앱에 새 사진을 쓰거나 마이크를 사용하지 않습니다. 파일 공유에 필요한 키를 활성화합니다. 원본과 내부 메타데이터는 Documents와 분리하고 내보내기만 Documents에 저장합니다.

Android: API 32 이하 외부 사진 읽기, API 33 이상 미디어 이미지 권한, API 34 이상 부분 접근 권한을 설정합니다. photo_manager 문서의 Android 13 호환 조건 때문에 READ_MEDIA_VIDEO도 선언되어 있지만 실제 요청/목록은 이미지 타입만 사용합니다. 외부 카메라 앱을 호출하므로 직접 CAMERA 런타임 권한을 선언하지 않으며 여타 광범위 저장 권한·위치·마이크 권한은 요구하지 않습니다. 파일 저장은 시스템 문서 생성 창을 사용합니다.

WorkManager/home_widget은 사용하지 않습니다. ProGuard 파일의 연결은 포함되어 있으며 WorkManager 패키지가 추후 추가되면 해당 Worker에 필요한 규칙을 검토해야 합니다.

## 검증 상태

이 패키지는 Flutter SDK 설치 없이 작성되었습니다. Python으로 CI 설정의 구문 및 권한 패치 동작을 검증하며 GitHub Actions에서 Flutter analyze, 테스트, 실제 빌드를 수행하도록 구성했습니다. 실기기 촬영, 제한 사진 권한, Android 문서 저장, iPad 공유 기능은 첫 빌드 후 기기 테스트가 필요합니다. Flutter와 각 플러그인이 변경되면 새 stable 버전에서 호환성 점검이 필요할 수 있습니다.

공식 참고 문서:
- Flutter Android 빌드: https://docs.flutter.dev/deployment/android
- Flutter iOS 빌드: https://docs.flutter.dev/deployment/ios
- photo_manager: https://pub.dev/packages/photo_manager
- share_plus: https://pub.dev/packages/share_plus
- archive: https://pub.dev/packages/archive
