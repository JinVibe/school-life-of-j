# SPEC: 대학원생 일정 앱

## 1. 핵심 개념

| 개념 | 설명 |
|---|---|
| 프로젝트 | 참여 중인 논문/연구 과제. 모든 회의, 할 일, 마감이 여기에 묶인다 (묶지 않아도 됨 = '기타') |
| 회의 | 단발성 회의 + 반복 회의 규칙(meeting_series). 회의록을 남기고, 회의 화면에서 바로 할 일을 만든다 |
| 할 일 | 내가 정한 마감(date). 출처 회의가 연결될 수 있다 |
| 외부 마감 | 학회 투고 등 바꿀 수 없는 일정(timestamptz). D-day로 보여준다 |
| 졸업요건 | 숫자형(학점 18/24) 또는 체크형(자격시험 통과). 논문 편수 요건은 프로젝트와 연결 |

가장 중요한 흐름: **회의 → 회의록 → 할 일 생성 → 홈에서 확인 → 완료**

## 2. 화면

하단 탭 4개: **홈 / 프로젝트 / 캘린더 / 졸업요건**. 전역 + 버튼(빠른 할 일 추가)

### 2.1 홈 (가장 중요)

위에서부터 이 순서로 섹션을 쌓는다. 비어 있는 섹션은 숨긴다.

1. **지난 일**: `due_date < 오늘` 이고 `status != done` 인 할 일. 빨간 텍스트로 "n일 지남"
2. **오늘**: 오늘 회의(시간순) + 오늘 마감 할 일
3. **이번 주**: 내일부터 7일 이내 마감 할 일, 날짜별로 묶어서 "12.3 (수)" 헤더
4. **다가오는 마감**: 미완료 외부 마감 중 가장 가까운 2개, "D-12 · NeurIPS 투고 (AoE)"
5. **졸업요건**: 한 줄 요약 (예: "학점 18/24 · 논문 0/1 · 자격시험 미완료"), 탭하면 졸업요건 탭으로

각 할 일 행: 체크박스 / 제목 / 오른쪽에 회색 작은 글씨로 프로젝트 short_name.
체크하면 바로 done 처리(취소선 후 1초 뒤 사라짐, 스낵바로 실행 취소 가능).
마감 없는 할 일은 홈에 넣지 않고 프로젝트 화면에서만 보인다.

### 2.2 빠른 추가 (바텀시트)

제목 한 줄 입력 + 프로젝트 선택(최근 사용 순 칩) + 마감 선택(오늘/내일/이번 주 금요일/날짜 직접).
엔터로 저장. 폰에서 3초 안에 추가 가능해야 한다.

### 2.3 프로젝트 목록 / 상세

- 목록: 진행 중 프로젝트(archived=false), 각 행에 남은 할 일 수, 다음 회의 날짜, 가장 가까운 외부 마감
- 상세: 상단에 제목, 역할, 목표 학회, 상태. 아래 세그먼트 탭 **할 일 / 회의 / 마감**
  - 할 일: 미완료(마감순) → 완료(접힘)
  - 회의: 다음 회의(반복 규칙에서 계산) + 지난 회의 타임라인(최신순, 회의록 첫 줄 미리보기)
  - 마감: 외부 마감 목록

### 2.4 회의 상세

- 날짜, 시간, 장소, 회의록(멀티라인 텍스트, 자동 저장)
- 하단 "이 회의에서 나온 할 일" 목록 + 추가 버튼 → 생성되는 할 일에 project_id, meeting_id 자동 연결
- 반복 회차를 처음 열면 그 시점에 meetings 행을 생성(materialize). `unique(series_id, starts_at)`로 중복 방지, upsert 사용
- 반복 회차 하나만 취소 가능(cancelled=true)

### 2.5 캘린더

월간 그리드. 날짜에 점 표시(회의/할 일/외부 마감 구분은 점 모양이나 개수로, 색 구분 금지).
날짜 탭하면 아래에 그날 항목 목록. 외부 패키지는 `table_calendar` 사용 가능.

### 2.6 졸업요건

- count형: "전공 학점 18 / 24 학점" + 얇은 진행 바. 값은 탭해서 수정
- 프로젝트가 연결된 count형: `current + (연결 프로젝트 중 accepted/published 수)`로 표시
- check형: 체크박스 + 마감일
- 기본 데이터는 비워 두고, 첫 진입 시 빈 상태 안내 문구 + 추가 버튼만 둔다 (요건은 내가 직접 입력)

### 2.7 로그인

이메일 + 비밀번호만. (매직 링크는 iOS에서 설치한 PWA가 아니라 Safari로 열려서 쓰지 않는다.)
세션 유지되므로 한 번 로그인하면 끝. 회원가입 화면은 만들지 않는다(계정은 Supabase 콘솔에서 직접 생성).

## 3. 홈 집계 로직 (순수 함수, 테스트 필수)

`features/home/domain/home_builder.dart`

```dart
HomeData buildHome({
  required DateTime now,
  required List<Task> tasks,
  required List<Meeting> meetings,          // materialize된 회의
  required List<MeetingSeries> series,
  required List<Deadline> deadlines,
  required List<Requirement> requirements,
  required Map<String, int> linkedAcceptedCounts, // requirementId -> 카운트
});
```

- 반복 회의 다음 회차 계산: `starts_on`부터 `interval_weeks` 간격으로 `weekday`에 해당하는 날, `ends_on` 이후 제외. 같은 시각의 meetings 행이 있으면 그 행을 우선(cancelled면 제외)
- 오늘 판단은 로컬 날짜 기준
- 테스트 케이스 최소: 연체/오늘/이번 주 경계(7일째 포함, 8일째 제외), 격주 반복, ends_on 경계, 취소된 회차, AoE 마감의 D-day, 완료된 항목 제외

## 4. 데이터 동기화

- 홈, 프로젝트 상세는 `supabase.from(...).stream(primaryKey: ['id'])`로 구독해서 다른 기기에서 바꾼 내용이 바로 반영되게 한다
- 쓰기는 낙관적 업데이트 후 실패하면 되돌리고 스낵바
- 오프라인 지원은 이번 범위에서 제외 (네트워크 오류 시 안내만)

## 5. PWA

- `web/manifest.json`: name "연구 일정", short_name "연구일정", display standalone, 흰색 theme/background, 192/512 아이콘 + maskable
- `web/index.html`: apple-touch-icon, `apple-mobile-web-app-capable`, status bar 스타일, viewport-fit=cover
- 노치/홈 인디케이터 영역은 SafeArea 처리
- Flutter 웹의 서비스 워커/PWA 캐싱 동작은 버전마다 바뀌고 있으니 **현재 stable 문서를 확인하고** 업데이트 후 옛 버전이 남지 않는 쪽으로 설정할 것
- 로딩 중 흰 화면 대신 index.html에 간단한 스플래시(앱 이름 텍스트) 표시

## 6. 배포

- `flutter build web --release` 결과(build/web)를 Cloudflare Pages 또는 Vercel에 정적 배포
- hash URL이라 별도 rewrite 설정 불필요
- 배포 스크립트나 GitHub Actions는 Phase 5에서 제안만 하고 내 확인 후 추가

## 7. 단계 (순서대로)

| Phase | 내용 | 완료 기준 |
|---|---|---|
| 1 | 프로젝트 생성, 패키지, 테마, 라우터, Supabase 연결, 로그인, 프로젝트 CRUD | 로그인 후 프로젝트 추가/수정/보관 가능 |
| 2 | 할 일 CRUD, 빠른 추가, **홈 화면 + home_builder 테스트** | 홈에 지난 일/오늘/이번 주가 정확히 분류됨, 테스트 통과 |
| 3 | 반복 회의 규칙, 회의 상세, 회의록, 회의에서 할 일 생성 | 반복 회의가 홈 '오늘'과 프로젝트 상세에 뜸 |
| 4 | 외부 마감(D-day, AoE 입력 지원), 졸업요건, 캘린더 | 홈 하단 두 섹션 동작 |
| 5 | PWA 설정, 아이콘, 스플래시, 배포 | 폰에서 홈 화면에 추가 후 standalone 실행 |

## 8. 이번 범위에서 제외

푸시 알림, 오프라인 모드, 다중 사용자/공유, 구글 캘린더 연동, 폰 바탕화면 위젯.
(나중에 위젯이 필요하면 같은 코드로 Android/iOS 빌드 후 `home_widget` 패키지로 추가)
