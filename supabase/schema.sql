-- 대학원생 일정 앱 스키마
-- Supabase 대시보드 > SQL Editor 에 통째로 붙여넣고 실행

-- ===== enum =====
create type project_status as enum (
  'idea', 'active', 'submitted', 'revision', 'accepted', 'published', 'dropped'
);
create type task_status as enum ('todo', 'doing', 'done');
create type requirement_kind as enum ('count', 'check');
create type paper_status as enum ('to_read', 'reading', 'read');

-- ===== updated_at 자동 갱신 =====
create or replace function set_updated_at() returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

-- ===== 프로젝트(논문/연구 과제) =====
create table projects (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  title       text not null,
  short_name  text,                 -- 홈 화면 태그용 짧은 이름 (예: "LLM양자화")
  my_role     text,                 -- 1저자, 공저자, 교신 등 자유 입력
  venue       text,                 -- 목표 학회/저널
  status      project_status not null default 'active',
  note        text,
  archived    boolean not null default false,
  sort_order  int not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ===== 반복 회의 규칙 (예: 매주 화 14:00 랩미팅) =====
create table meeting_series (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null default auth.uid() references auth.users on delete cascade,
  project_id      uuid references projects on delete cascade,  -- null이면 프로젝트 무관(랩 전체 미팅 등)
  title           text not null,
  weekday         smallint not null check (weekday between 1 and 7),  -- 1=월 ... 7=일 (Dart DateTime.weekday와 동일)
  start_time      time not null,
  duration_min    int not null default 60,
  interval_weeks  int not null default 1 check (interval_weeks >= 1),
  starts_on       date not null,
  ends_on         date,
  location        text,
  active          boolean not null default true,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

-- ===== 실제 회의 (단발성 회의 + 반복 회의 중 기록을 남긴 회차) =====
create table meetings (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  project_id  uuid references projects on delete cascade,
  series_id   uuid references meeting_series on delete set null,
  title       text not null,
  starts_at   timestamptz not null,
  duration_min int not null default 60,
  location    text,
  notes       text,                 -- 회의록 (마크다운 평문)
  cancelled   boolean not null default false,  -- 반복 회차 하나만 취소할 때
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (series_id, starts_at)     -- 같은 반복 회차가 두 번 생기지 않게
);

-- ===== 할 일 =====
create table tasks (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users on delete cascade,
  project_id    uuid references projects on delete cascade,   -- null이면 '기타'
  meeting_id    uuid references meetings on delete set null,  -- 어떤 회의에서 나온 일인지
  title         text not null,
  detail        text,
  due_date      date,
  due_time      time,
  status        task_status not null default 'todo',
  priority      smallint not null default 0,  -- 0 보통, 1 중요
  completed_at  timestamptz,
  sort_order    int not null default 0,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- ===== 외부 마감 (학회 투고, 리버틀, 카메라레디 등 바꿀 수 없는 일정) =====
create table deadlines (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  project_id  uuid references projects on delete cascade,
  title       text not null,
  due_at      timestamptz not null,     -- 정확한 시각으로 저장 (AoE는 UTC-12로 환산)
  tz_label    text not null default 'KST',  -- 원래 표기 (KST, AoE, PST ...) 표시용
  url         text,
  done        boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ===== 졸업요건 =====
create table requirements (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  title       text not null,            -- 예: 전공 학점, 1저자 논문, 자격시험, 영어
  kind        requirement_kind not null,
  target      numeric,                  -- count일 때 목표치
  current     numeric not null default 0,  -- count일 때 수동 입력분
  unit        text,                     -- 학점, 편 ...
  due_date    date,
  done        boolean not null default false,  -- check일 때 사용
  note        text,
  sort_order  int not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- 논문 편수 요건에 프로젝트 연결 (accepted/published 상태면 자동 카운트)
create table requirement_projects (
  requirement_id uuid not null references requirements on delete cascade,
  project_id     uuid not null references projects on delete cascade,
  user_id        uuid not null default auth.uid() references auth.users on delete cascade,
  primary key (requirement_id, project_id)
);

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

-- ===== 인덱스 =====
create index on tasks (user_id, status, due_date);
create index on tasks (project_id);
create index on meetings (user_id, starts_at);
create index on deadlines (user_id, due_at);
create index on papers (user_id, status);
create index on papers (project_id);

-- ===== 트리거 + RLS (모든 테이블 공통) =====
do $$
declare t text;
begin
  foreach t in array array['projects','meeting_series','meetings','tasks','deadlines','requirements','papers']
  loop
    execute format(
      'create trigger %I_updated_at before update on %I for each row execute function set_updated_at()', t, t);
  end loop;

  foreach t in array array['projects','meeting_series','meetings','tasks','deadlines','requirements','requirement_projects','papers']
  loop
    execute format('alter table %I enable row level security', t);
    execute format(
      'create policy "own rows" on %I for all using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
  end loop;
end $$;

-- ===== 기기 간 실시간 동기화 =====
alter publication supabase_realtime add table
  projects, meeting_series, meetings, tasks, deadlines, requirements, requirement_projects, papers;
