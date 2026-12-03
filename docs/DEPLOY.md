# 배포 (Phase 5)

정적 파일(`build/web`)만 올리면 된다. hash URL(`/#/home`)이라 rewrite 설정은 필요 없다.

## 1. 빌드

```bash
flutter build web --release --dart-define-from-file=env.json
```

- `env.json`의 `SUPABASE_URL`, `SUPABASE_ANON_KEY`가 `main.dart.js`에 들어간다.
  anon(publishable) 키는 원래 공개되는 키이고, 데이터는 RLS로 보호된다.
- 루트가 아닌 경로(예: `https://example.com/app/`)에 올릴 때만 `--base-href /app/` 추가.

## 2. 올리기 (둘 중 하나)

**Cloudflare Pages**

```bash
npx wrangler pages deploy build/web --project-name school-life
```

처음 실행하면 로그인 창이 뜨고 프로젝트가 만들어진다. 이후에는 같은 명령으로 새 버전이 올라간다.

**Vercel**

```bash
npx vercel deploy build/web --prod
```

처음 실행하면 로그인과 프로젝트 연결 질문이 나온다. Framework는 "Other", 빌드 명령은 없음.

> 대시보드의 "Git 연동 자동 빌드"는 쓰지 않는다. 호스팅 서버에 Flutter가 없고, env.json도 저장소에 없기 때문.
> 자동화가 필요하면 GitHub Actions(Secrets에 키 저장 → 빌드 → 배포)를 따로 추가한다.

## 3. Supabase 설정 (한 번만)

- Authentication → Sign In / Providers → **Allow new users to sign up 끄기**.
  앱에 회원가입 화면은 없지만, anon 키가 공개되므로 API로 직접 가입하는 것을 막아 둔다.
- 비밀번호 로그인만 쓰므로 Site URL / Redirect URL 설정은 필요 없다.

## 4. 폰에 설치

- **iPhone**: Safari로 배포 주소 열기 → 공유 → "홈 화면에 추가"
- **Android**: Chrome으로 열기 → 메뉴 → "앱 설치" 또는 "홈 화면에 추가"

홈 화면 아이콘으로 실행하면 주소창 없이(standalone) 열린다.

## 업데이트 반영

Flutter의 서비스 워커는 deprecated 되어 등록하지 않는다(`web/flutter_bootstrap.js`).
그래서 오프라인 캐시가 없고, 새로 배포하면 다음 실행 때 바로 새 버전이 뜬다.
(Cloudflare Pages, Vercel 모두 정적 파일을 매번 재검증하는 캐시 헤더가 기본값이다.)
옛 화면이 계속 보이면 앱을 완전히 닫았다가 다시 열면 된다.
