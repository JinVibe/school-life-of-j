# CLAUDE.md

대학원생용 개인 일정 앱. 여러 논문 프로젝트의 회의, 할 일, 외부 마감, 졸업요건을 한곳에서 보고
"지금 당장 해야 할 일"을 홈 화면에서 바로 확인하는 것이 목적이다.
사용자는 1명(나)이고, 폰(PWA 설치)과 노트북 웹에서 같은 데이터를 쓴다.

상세 요구사항: `docs/SPEC.md` / DB 스키마: `supabase/schema.sql`
작업 시작 전에 두 파일을 먼저 읽을 것.

## 스택

- Flutter (stable 최신), 타깃은 **web 우선**. 나중에 Android/iOS 빌드도 가능하도록 web 전용 API(dart:html 등) 직접 사용 금지
- 백엔드: Supabase (Postgres + Auth + Realtime), 패키지 `supabase_flutter`
- 상태관리: `flutter_riverpod` (코드 생성 없이 수동 Provider)
- 라우팅: `go_router` (정적 호스팅이므로 hash URL 전략 유지)
- 날짜: `intl` (ko_KR 로케일), 주 시작은 월요일
- 모델: 코드 생성(freezed, json_serializable) 쓰지 않고 불변 클래스 + `fromJson`/`toJson` 수동 작성

## 폴더 구조

```
lib/
  main.dart
  app/            # 라우터, 테마, 앱 셸(하단 탭)
  core/           # supabase 클라이언트, 날짜 유틸, 공통 위젯
  features/
    home/         # 홈 집계 로직(순수 함수) + 화면
    projects/
    tasks/
    meetings/
    deadlines/
    requirements/
    auth/
  각 feature 안: data/(repository) · domain/(모델, 순수 로직) · ui/(화면, 위젯)
test/             # 순수 로직 단위 테스트
supabase/schema.sql
docs/SPEC.md
```

## 규칙

- Supabase 호출은 repository 안에서만. 위젯에서 `Supabase.instance.client` 직접 호출 금지
- 모든 테이블에 RLS가 켜져 있다. insert 시 `user_id`는 DB 기본값(auth.uid())에 맡기고 클라이언트에서 보내지 않는다
- 홈 화면 집계(연체/오늘/이번 주 분류, 반복 회의 다음 일정 계산, D-day)는 `features/home/domain`의 **순수 함수**로 작성하고 반드시 단위 테스트를 붙인다. "오늘"은 인자로 받는다(DateTime.now() 직접 호출 금지)
- 날짜만 있는 값(할 일 마감)은 `date`, 시각이 중요한 값(회의, 학회 마감)은 `timestamptz`. 화면 표시는 항상 기기 로컬 시간(KST)
- 키는 하드코딩 금지. `--dart-define-from-file=env.json`으로 주입하고 `env.json`은 .gitignore
- UI 문구는 전부 한국어

## 디자인 원칙

- 한국 앱 느낌의 **심플한 미니멀**. 흰 배경, 회색 계열 텍스트 위계, 얇은 구분선 위주
- 색으로 구분하지 않는다. 프로젝트 구분은 작은 회색 텍스트 태그로. 강조색은 하나(포인트 1색)만 쓰고, 연체 표시에만 빨간 텍스트 허용
- 카드 그림자, 그라데이션, 이모지, 장식 아이콘 남발 금지. 아이콘은 탭바와 필수 액션에만
- 폰트: Pretendard Regular/SemiBold 두 굵기만 asset으로 번들 (CanvasKit의 한글 폰트 폴백 지연 방지)
- 모바일 폭(360~430px) 기준으로 먼저 만들고, 넓은 화면에서는 최대 폭 640px로 가운데 정렬

## 명령어

```bash
flutter pub get
flutter run -d chrome --dart-define-from-file=env.json
flutter analyze
flutter test
flutter build web --release --dart-define-from-file=env.json
```

## 작업 방식

- `docs/SPEC.md`의 단계(Phase) 순서대로 진행하고, 단계마다 `flutter analyze`와 `flutter test`가 통과한 상태로 끝낸다
- 단계를 마치면 무엇을 했는지, 내가 직접 확인해야 할 것(Supabase 콘솔 작업 등)을 짧게 정리해서 알려줄 것
- 스펙에 없는 기능은 임의로 추가하지 말고 제안만 할 것
