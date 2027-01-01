# 수호묘 특공대 서비스 성격표

마지막 확인: 2026-12-31 (v15.18.0)

## 1. 한 줄 성격과 지금 단계
- 고양이가 덮쳐서 집을 지키는 세로 도트 슈팅. 한 판 몇 분, 혼자 하는 게임(주간 순위만 함께).
- 지금 단계: 1 출시 전. 구글 비공개 테스트 중, 정식 출시 전.
- 플랫폼: Android · iOS(TestFlight) · 웹(테스트 주소는 잠금).

## 2. 기본 장치 현황
| 장치 | 위치 | 메모 |
|---|---|---|
| 세이브 보호 | `Profile.load`(`lib/data/profile.dart`) | 켤 때마다 사본, 날이 바뀌면 그 전 사본도 보관. 깨지면 원본을 따로 두고 사본으로 복구. 복구본은 클라우드를 덮지 않고 고르게 한다 |
| 클라우드 저장 | `lib/data/cloud_sync.dart` | 계정은 선택, 모든 플랫폼 공용 |
| 오류 수집 | `Ops.error`(`lib/services/ops.dart`) → `/api/ops/error` | 같은 오류는 한 줄로 세고 90일 보관 |
| 분석 이벤트 | `Ops.event` → `/api/ops/events` | 이름 목록은 `server/src/ops.mjs` `opsEvents`. 새 이벤트는 여기 먼저 넣고 서버를 배포. 180일 보관 |
| 구글 애널리틱스 | `Telemetry.event`(`lib/services/telemetry.dart`) → Firebase `purrtectors-raviok`, GA4 572049114 | 폰 출시판만. `flight_start`·`flight_end`(reached=도달 구간)·`ad_watched`·`goods_bought` 네 개. 동의가 필요한 지역에서는 안 보냄. 설정 파일은 공개 저장소에 넣지 않는다: 원본 `Game-Management/.local/firebase/purrtectors/`, 자리 `android/app/`·`ios/Runner/`. 없으면 꺼진 채 빌드 |
| 의견 보내기 | 설정 › 편지(`lib/ui/letter.dart`) → `/api/ops/feedback` | 3~1000자, IP마다 10분에 5통, 1년 보관. Worker 비밀값 `FEEDBACK_WEBHOOK`을 넣으면 디스코드로도 간다(넣기 전에 방침 5절에 Discord를 더한다) |
| 공지·점검·강제 업데이트·광고 한도 | `/api/ops/live`, `lib/ui/news.dart` | `python tools/ops.py live set 파일` |
| 업데이트 알림 | `lib/services/update_service.dart` | Android는 Play 인앱 업데이트, iOS는 Apple 조회, 웹은 `version.json`. 사흘에 한 번 |
| 버전 표시 | 설정 왼쪽 위 | 개발자 도구는 웹과 디버그 빌드에만 있다(`--dart-define=DEV_TOOLS=true`로 켤 수 있음) |

수집은 정식 빌드에서만 돌고, PC 시험판(127.0.0.1)과 시험에서는 꺼져 있다. 첫 판을 마치기 전에는 안내 창을 띄우지 않는다.

### 매일 보는 법
`python tools/ops.py report 7` — 날짜별 사람·출격, 처음 온 사람이 첫 판·둘째 판까지 간 수, 다음 날 다시 온 수, 광고 자리별 결과, 상점, 오류, 의견.

### 공지 문서
```json
{
  "minBuild": 0,
  "notice": {"id": "2027-newyear", "ko": "…", "en": "…", "until": "2027-01-05T00:00:00+09:00"},
  "maintenance": {"ko": "…", "en": "…", "from": "2027-01-03T02:00:00+09:00", "to": "2027-01-03T04:00:00+09:00"},
  "ads": {"runBonus": 3, "life": 3, "supplyBox": 1}
}
```
- 쓰지 않는 줄은 뺀다. 한국어와 영어가 둘 다 있어야 나온다. 같은 `id`의 공지는 한 번만 보인다.
- 점검은 시간대가 붙은 시작·끝이 둘 다 있고 24시간을 넘지 않아야 하며, 알리기만 하고 놀이를 막지 않는다.
- `minBuild`는 그 아래 빌드에 닫을 수 없는 업데이트 창을 띄운다. 스토어에 새 버전이 실제로 있을 때만 막는다.

## 3. 수익 구조
- 보상형 광고(세 자리)와 결제(상품 5종, 두 스토어에 등록됨, 판매는 아직 꺼짐). 배너·전면 광고는 쓰지 않는다. 자리·한도·가격은 `GOOGLE_PLAY_MONETIZATION_PLAN.md` 맨 위.
- 광고 동의 창은 첫 판을 마친 뒤 로비에서 뜬다. 광고는 한 편을 미리 받아 둔다(55분이 지나면 버림).
- 유료 상품은 그 스토어가 실제로 팔 때만 진열한다. 웹에서는 구경만 된다. 켜고 끄기는 `python tools/enable_shop.py`.

## 4. 붙잡기
- 첫 실행: 프롤로그 → 바로 첫 판. 첫 언어는 기기 언어(한국어가 아니면 영어).
- 리뷰 요청·초대·알림: 없음(정식 출시 뒤).
- 매일 부탁 셋, 주간 놀이와 순위표. 순위표는 계정 없이 셋째까지 볼 수 있고 이름을 올릴 때만 계정이 필요하다.

## 5. 출시·스토어
- `com.raviok.purrtectors`, 기본 언어 영어 + 한국어. 글과 콘솔 신고 답은 `store/listing.md`.
- 스크린샷 `python tools/store_screenshots.py`, 대표 그림 `python tools/make_store_graphics.py`.
- 방침·계정 삭제·app-ads.txt: Worker `purrtectors`(`release/pages/`).

## 6. 지표 기준
- 매일 볼 숫자: 첫 판을 끝낸 비율, 첫 판 → 둘째 판, 다음 날 다시 온 비율. 목표: 미정(테스터 숫자가 모이면 정한다).
