-- 이미 schema.sql 을 실행한 DB에 '읽은 논문' 기능을 추가한다. (한 번만 실행)
-- Supabase 대시보드 > SQL Editor 에 붙여넣고 실행
-- 새로 만드는 DB라면 schema.sql 에 이미 들어 있으니 실행하지 않는다.

create type paper_status as enum ('to_read', 'reading', 'read');

-- ===== 읽은 논문 (요약: 문제/방법/결과/내 생각) =====
create table papers (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  project_id  uuid references projects on delete set null,  -- 선택. 프로젝트가 지워져도 논문은 남긴다
  title       text not null,
  authors     text,                 -- 자유 입력 (예: "Vaswani et al.")
  year        smallint,
  venue       text,                 -- 학회/저널
  url         text,                 -- arXiv, DOI 등
  status      paper_status not null default 'to_read',
  read_on     date,                 -- 읽은 날짜
  problem     text,                 -- 요약: 문제
  method      text,                 -- 요약: 방법
  result      text,                 -- 요약: 결과
  my_thoughts text,                 -- 요약: 내 생각
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index on papers (user_id, status);
create index on papers (project_id);

create trigger papers_updated_at before update on papers
  for each row execute function set_updated_at();

alter table papers enable row level security;
create policy "own rows" on papers for all
  using (user_id = auth.uid()) with check (user_id = auth.uid());

alter publication supabase_realtime add table papers;
