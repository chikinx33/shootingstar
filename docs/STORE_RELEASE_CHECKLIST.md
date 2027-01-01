# 스토어 출시 전 필수 항목

2026-10-26 v12.12.0 사용자 확정 게임 이름: 한국어 **수호묘 특공대**, 영어 **Purrtectors**, 스토어 영문 전체 이름 **Purrtectors: Cat Sky Squad**(장르가 보이도록 부제). 앱 제목·웹 제목(언어별)·로딩 접근성 이름·웹 manifest·안드로이드 `app_name`(values / values-en)에 반영했다. 저장 키·백업 형식 id·패키지 이름(`shootingstar`)은 호환을 위해 그대로 둔다. 출시 전 Google Play·App Store에서 같은 이름이 있는지 실제 검색으로 확인한다(이미 있는 고양이 슈팅 'Whisker Squadron'과는 겹치지 않음).

## Google Play 등록·비공개 테스트 (2026-10-26, v12.12.2 코드 129)

사용자 지시("구글 스토어에 등록하고 비공개 테스트 신청해줘")로 RAVIOK 개발자 계정에 앱을 만들고 비공개 테스트를 검토에 보냈다. 이 계정은 2023-11 이후 개인 계정이라 **비공개 테스트 12명 이상·14일 연속 참여** 뒤에만 프로덕션 신청이 된다. 위 과금·광고 항목이 끝나기 전에는 프로덕션을 신청하지 않는다.

- 앱: `Purrtectors: Cat Sky Squad` / 한국어 `수호묘 특공대`, 패키지 `com.raviok.purrtectors`, 기본 언어 en-US + ko-KR 번역, 게임 › 아케이드, 무료
- 업로드 키: `D:\Codex\Shootingstar\keys\purrtectors-upload.jks`(별칭 `purrtectors-upload`, CN=RAVIOK). 비밀번호는 `android/key.properties`에만 있고 저장소에 올리지 않는다. Play 앱 서명 사용.
- 빌드: `PUB_CACHE=F:/NKW/App/Shootingstar/.pub-cache`로 `flutter build appbundle --release`(한글 사용자 경로에서 jni 빌드가 깨짐). 이번 빌드는 광고 SDK 초기화를 끄고 AD_ID 권한을 뺐으며 결제는 동작하지 않는다.
- 웹 문서(Worker `purrtectors`, `release/pages/`): 개인정보처리방침 https://purrtectors.chikinx1.workers.dev/privacy · 계정 삭제 https://purrtectors.chikinx1.workers.dev/delete-account
- 앱 콘텐츠 신고(2026-12-31): **광고 있음**, 로그인 정보 불필요(계정은 선택), 타겟 13세 이상, 광고 ID 미사용, 정부·금융·건강 해당 없음. 콘텐츠 등급(IARC): 판타지·만화풍 비인간 대상 폭력(멀리서 자주, 피 없음), 사용자 상호작용 있음(닉네임, 채팅 없음), 디지털 구매 있음, 유료 무작위 아이템 없음(2027-01-01 제출).
- 데이터 보안(2026-12-31): 모두에게서 필수로 — 대략적인 위치·앱 상호작용·진단·기기 또는 기타 ID(AdMob과 공유: 애널리틱스, 광고, 사기 예방), 비정상 종료 로그(공유 안 함). 선택 — 이름(닉네임)·사용자 ID·기타 사용자 제작 콘텐츠(편지)·기타 작업(저장·점수), 공유 안 함. 전송 암호화, 계정 생성 = 사용자 이름+비밀번호, 삭제 URL 위와 같음.
- 스토어 등록정보: 글은 `store/listing.md`, 업로드용 폴더는 `python tools/play_listing_folder.py`로 만든 `store/play/`를 `Game-Management/play/store_listing.py`로 올린다(아이콘 512, 대표 이미지 1024x500, 휴대폰 스크린샷 1080x1920 8장, 언어별). 연락처 raviok0623@gmail.com, 웹사이트 https://purrtectors.chikinx1.workers.dev/
- 트랙: 내부 테스트(목록 `Raviok 운영자`)와 비공개 테스트 Alpha(178개 국가, 목록 `Doply Test`·`Raviok 운영자`, 의견 raviok0623@gmail.com). 두 트랙 모두 15.20.0 코드 178(2027-01-01).
- 업로드: `python F:/NKW/App/Game-Management/play/upload.py purrtectors <aab> "<버전 (코드)>" <한국어 노트> <영어 노트>`가 내부+비공개에 함께 올린다. 상태는 `play/status.py purrtectors`.
- 올리기 전 확인: `android`에서 `gradlew :app:packageReleaseUniversalApk`로 AAB에서 통합 APK를 뽑아 에뮬레이터에 설치하고, 첫 실행·전투·귀환을 본다(R8 오류는 다른 시험에서 안 보인다).
- 정식 출시 신청 답안: `docs/PRODUCTION_APPLICATION.md`. 신청은 2027-01-03 04시 이후에 가능하다.
- 스토어 글·스크린샷·대표 그림은 2026-12-31에 지금 게임 모습으로 다시 만들어 Play에 올렸다. 원본은 `store/`.

## App Store iOS 프로젝트 (2026-12-18, v13.1.5)

운영 본부 요청(엔케님 지시로 App Store 등록 진행, 승인이 나도 배포하지 않음)으로 `ios/`를 추가했다. iOS 빌드·업로드는 운영 본부의 클라우드 빌드가 맡는다.
- 구글 애널리틱스가 든 앱을 올릴 때: `release/pages`의 개인정보처리방침을 먼저 배포한다. 데이터 보안은 이미 적은 종류(대략적인 위치·앱 상호작용·기기 ID, 목적 애널리틱스)와 같아 새로 더할 종류는 없고, 구매 내역(Purchase history)의 목적에 Analytics만 더한다(179 이상을 올릴 때 플레이 콘솔에서). App Store 개인정보 라벨에는 같은 항목을 애널리틱스 목적으로 적는다. 깃허브 iOS 빌드는 저장소 비밀값 `GOOGLE_SERVICE_INFO_PLIST_B64`(plist를 base64로)를 풀어 넣는다. 비밀값이 없으면 통계가 꺼진 채 빌드된다.
- **아이폰 공개는 엔케님 말씀 때만 한다.** 심사에서 승인돼도 공개하지 않는다(App Store 공개 방식 MANUAL).
- 번들 ID `com.raviok.purrtectors`, 표시 이름 Purrtectors(ko.lproj `수호묘 특공대`), iPhone 전용·세로 고정·전체 화면, 최소 iOS 15.0(퍼즐나이트와 같음).
- 앱 아이콘 세트는 `store/ios/AppIcon-1024.png`와 같은 불투명 그림이며 `tools/make_app_icon.py`가 함께 내보낸다.
- AdMob(2026-12-18): iOS 앱 ID `ca-app-pub-1789414876927818~2005847541`은 `ios/Flutter/Release.xcconfig`의 `SS_ADMOB_APP_ID`에, iOS 보상형 단위 `.../1088672497`은 `lib/services/commerce_config.dart`에 있다. Debug.xcconfig와 디버그 빌드는 구글 시험 번호를 쓴다. SKAdNetwork 목록은 퍼즐나이트와 같다.
- 보상형 광고는 안드로이드·iOS 모두 켜져 있고(`adsSupported`), 동의 흐름(UMP)도 같다. Info.plist에 `NSUserTrackingUsageDescription`(en/ko)이 있어, AdMob 콘솔에서 IDFA 안내 메시지를 게시하면 UMP가 ATT 창을 띄운다. 그러면 App Store 개인정보 라벨에 추적(광고 데이터)을 적어야 한다.
- 인앱 결제는 StoreKit 2로 두 스토어를 함께 지원한다. App Store 상품 5종·글·스크린샷은 초안으로 등록돼 있고 심사에는 내지 않았다.

사용자 확정 지시 · 2026-10-17:

> 실제 과금·광고 연동은 메모해 두었다가 반드시 스토어 출시 전에 구현해야 한다.

실제 과금과 광고의 연동·검증이 끝나기 전에는 스토어 출시 준비 완료로 판단하거나 출시를 진행하지 않는다. 다음 항목은 현재 미완료다. SDK 설치, 버튼 표시, 모의 응답만으로 완료 처리하지 않는다.

## 실제 과금

2026-10-26 v12.13.0: 상품·광고 구성을 **1단계 안(광고 4곳·상품 5종·계정 없이 동작)**으로 바꿨다. 설계, 지금 상태, 켜는 순서, 시험 구매표는 `GOOGLE_PLAY_MONETIZATION_PLAN.md` 맨 위. 아래 항목은 폰 검증 전이라 아직 체크하지 않는다.

2026-10-20 승인으로 외형 프레임·배지1종/국내 기준4,900원과 AdMob 선택 보상20 C/출격1회/UTC 하루2회는 확정했다. v10.0.29에서 SDK 어댑터와 서버 원장·검증·복원·회수·SSV·동기화 중복 방지를 구현했다. 아래 체크박스는 실제 ID와 Android/제공자 환경 증거까지 요구하므로 아직 완료 표시하지 않는다.

- [x] 출시 플랫폼 확정: **Android Google Play**.2026-10-19 사용자 답변.
- [x] 판매 상품·가격을 확정하고 실제 스토어 상품 ID·결제 SDK를 연결한다.
- [ ] 서버 영수증 검증과 거래 기록을 구현하고, 검증한 구매에만 상품·재화를 지급한다. 재시도·중복 통지·재접속으로 중복 지급되지 않도록 한다.
- [ ] 구매 성공·취소·실패·대기·응답 유실 후 복구를 플랫폼 테스트 환경에서 검증한다. 선택한 상품 유형에 필요한 구매 복원·소비/승인·환불 처리를 검증한다.
- [ ] 출시용 상품·환경 설정과 테스트 결과를 기록한다.

## 실제 광고

- [ ] 광고 제공자와 노출 위치·형식·보상을 확정하고 실제 광고 SDK·앱/광고 단위 ID를 연결한다.
- [ ] 보상형 광고는 검증된 완료에만 보상을 지급하며, 중복 콜백·앱 재진입으로 중복 지급되지 않도록 한다.
- [ ] 테스트 광고로 로드·재생·완료·중단·실패·광고 없음 상황을 검증한다. 광고를 완료하지 못한 경우 보상을 지급하지 않는다.
- [ ] 출시용 광고 설정과 테스트 결과를 기록한다.

## 업데이트 알림 (출시 전 필수, 2026-12-11 엔케님 지시)

모든 게임은 업데이트 알림이 나가는 모든 플랫폼에 있어야 한다. v15.18.0에서 `lib/services/update_service.dart`와 `lib/ui/news.dart`로 구현했다. 공지 파일에 최신 빌드 번호를 손으로 적는 방식은 쓰지 않는다. Android와 iPhone은 스토어에서 받은 앱에서 아직 확인하지 않았다.

- [x] 안드로이드: Play 인앱 업데이트(`in_app_update`)로 새 버전을 알리고 받게 한다.
- [x] 아이폰: Apple 조회 `itunes.apple.com/lookup?bundleId=`로 스토어 버전을 비교해 알린다.
- [x] 웹: 배포된 `version.json`의 빌드가 더 높으면 새로 고침을 안내한다.
- [x] **업데이트 알림은 모든 자리 숫자를 견준다. 버전 이름 때문에 막히면 안 된다**(`UpdateService.newerVersion`, 시험 `test/ops_test.dart`). 앱 안 버전은 `pubspec.yaml`과 같아야 하며 이것도 같은 시험이 본다.
- [x] 강제 업데이트: 공지 문서의 `minBuild`(`docs/SERVICE_PROFILE.md` 2절).

## 출시 직전 확인

- [ ] 위 과금·광고 항목이 모두 완료되고, 테스트/출시 환경 구분과 플랫폼에서의 동작 증거가 확보되어 있다.
- [ ] 기존 계정·저장·재화·장비 진행이 보존되는지 확인한다.
- [ ] 지원 연락처·개인정보 처리 주체·수집 목적/보관 기간을 확정하고 실제 연락/처리 경로를 제품에 연결한다.
- [ ] 계정 삭제의 앱 내 경로와 스토어에 등록할 작동하는 외부 삭제 요청 URL을 확인한다. 앱 내 삭제 구현만으로 외부 요청 경로를 완료 처리하지 않는다.
- [ ] 확정한 최소 사양의 실제 기기에서 입력·장시간 프레임/발열·음향·저장/복구를 확인한다. 데스크톱 Chrome의 CPU 감속 검사는 실기기 증거를 대체하지 않는다.
- [ ] 초보/숙련 이용자의 규칙 이해·첫 실패·3회 반복 플레이를 관찰하고 치명적 혼동을 해결한다.

## v10.0.26에서 구현한 기반과 남은 외부 정보

현재 비밀번호 재확인을 요구하는 앱 내 계정 삭제, 서버 계정/세션/저장 이력/길드 개인 기록의 외래 키 삭제, 이 기기의 진행/중단 전투/출격 기록/임시 백업 정리, 기기·클라우드 저장 차이와 직접 복사하는 진단 안내를 구현했다. 격리된 로컬 D1에서 삭제와 두 세션 무효화를 검증했다. 실제 운영 계정을 테스트로 삭제하지 않았다.

공유 길드의 집계값은 유지하며 다른 기기에 남은 로컬 데이터는 그 기기에서 삭제해야 한다. 요청 제한 버킷은 기존 만료 정리 규칙을 따른다. 외부 삭제 요청 URL, 지원 연락처, 정책 문구와 실제 업무 처리는 아직 확정되지 않았다. 법적/스토어 준수 완료를 뜻하지 않는다.

실제 상품/광고 ID, 게시자·지원 연락처/정책, Console 소유와 서명은 아직 없다. 승인된 모델 이외의 상품이나 예제 ID를 운영 확정 자료로 사용하지 않는다. 비밀 키를 채팅으로 요청하지 않는다.

공식 구현 기준: [Google Play 계정 삭제](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en), [Play 결제 백엔드 검증](https://developer.android.com/google/play/billing/backend?hl=en), [Flutter AdMob 서버 측 보상 검증](https://developers.google.com/admob/flutter/ssv). 플랫폼/제공자 확정 뒤 해당 기준으로 연결하고 실제 테스트 결과를 남긴다.

소스 기반은 구현했으며 실제 제공자 연동과 기기 검증은 남은 작업으로 추적한다. 이 문서는 지금 유료 호출이나 실제 결제를 실행하라는 지시가 아니다. Android APK 빌드 금지 지시도 유지한다.

v10.0.28: 현재 경제를 대조한 상품·광고 초안과 실제 구현 계약은 `GOOGLE_PLAY_MONETIZATION_PLAN.md`에 둔다. 비밀 없는 설정 `release/google_play.json`과 `tools/google_play_readiness.py`는 현재15개 미완료를 보고한다. 이 도구는 설정/증거의 구조를 검사하고 자료가 갖춰져도 수동 검토를 요구한다. SDK 설치나 모의 증거를 실제 연동으로 인정하지 않는다.

v10.0.29: 승인 설계의 연동 구조와 운영 비활성 상태를 구현·검증했다. 사전 검사상 플랫폼/SDK 존재3개 확인·13개 미완료다. 실제 상품/광고 ID·연락처/정책·서명·Android 실거래/광고/실기기/이용자 검증 항목을 완료로 바꾸지 않는다. APK 빌드는 실행하지 않았다.
