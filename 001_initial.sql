-- NOVIN EXAM v1 — run in Supabase SQL editor.
create extension if not exists pgcrypto;

create type public.user_role as enum ('teacher','student');
create type public.cefr_level as enum ('A1','A2','B1','B2');
create type public.exam_status as enum ('draft','published','archived');
create type public.session_status as enum ('in_progress','submitted','locked','expired');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role public.user_role not null default 'student',
  display_name text not null,
  student_code text unique,
  level public.cefr_level,
  created_at timestamptz not null default now(),
  check ((role = 'teacher' and student_code is null) or role = 'student')
);

create table public.exams (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  level public.cefr_level not null,
  instructions text default '',
  status public.exam_status not null default 'draft',
  created_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  published_at timestamptz
);

create table public.exam_sections (
  id uuid primary key default gen_random_uuid(),
  exam_id uuid not null references public.exams(id) on delete cascade,
  section_type text not null check (section_type in ('reading','writing','read_aloud','vocabulary','grammar','listening')),
  title text not null,
  position integer not null,
  duration_seconds integer not null check (duration_seconds between 30 and 7200),
  content jsonb not null default '{"blocks":[]}'::jsonb,
  file_path text,
  enabled boolean not null default true,
  unique(exam_id, position)
);

create table public.exam_assignments (
  exam_id uuid not null references public.exams(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  assigned_at timestamptz not null default now(),
  primary key(exam_id, student_id)
);

create table public.exam_sessions (
  id uuid primary key default gen_random_uuid(),
  exam_id uuid not null references public.exams(id),
  student_id uuid not null references public.profiles(id),
  status public.session_status not null default 'in_progress',
  active_section_id uuid references public.exam_sections(id),
  section_started_at timestamptz,
  section_deadline timestamptz,
  started_at timestamptz not null default now(),
  submitted_at timestamptz,
  unique(exam_id, student_id)
);

create table public.exam_answers (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.exam_sessions(id) on delete cascade,
  section_id uuid not null references public.exam_sections(id),
  question_key text not null,
  answer jsonb not null default '""'::jsonb,
  updated_at timestamptz not null default now(),
  unique(session_id, section_id, question_key)
);

create table public.violation_logs (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.exam_sessions(id) on delete cascade,
  event_type text not null check (event_type in ('fullscreen_exit','visibility_hidden','copy_attempt','paste_attempt','context_menu','connection_lost','other')),
  details jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now(),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  teacher_decision text check (teacher_decision in ('no_action','warning','resume','lock_session'))
);

create or replace function public.is_teacher() returns boolean language sql stable security definer set search_path=public as $$
  select exists(select 1 from public.profiles where id=auth.uid() and role='teacher');
$$;
create or replace function public.is_assigned_student(p_exam uuid) returns boolean language sql stable security definer set search_path=public as $$
  select exists(select 1 from public.exam_assignments where exam_id=p_exam and student_id=auth.uid());
$$;

alter table public.profiles enable row level security;
alter table public.exams enable row level security;
alter table public.exam_sections enable row level security;
alter table public.exam_assignments enable row level security;
alter table public.exam_sessions enable row level security;
alter table public.exam_answers enable row level security;
alter table public.violation_logs enable row level security;

create policy "profile self or teacher read" on public.profiles for select using (id=auth.uid() or public.is_teacher());
create policy "teacher manages profiles" on public.profiles for all using (public.is_teacher()) with check (public.is_teacher());
create policy "teacher manages exams" on public.exams for all using (public.is_teacher()) with check (public.is_teacher());
create policy "students see assigned published exams" on public.exams for select using (status='published' and public.is_assigned_student(id));
create policy "teacher manages sections" on public.exam_sections for all using (public.is_teacher()) with check (public.is_teacher());
create policy "students read assigned sections" on public.exam_sections for select using (exists(select 1 from public.exam_assignments a join public.exams e on e.id=a.exam_id where a.student_id=auth.uid() and a.exam_id=exam_sections.exam_id and e.status='published'));
create policy "teacher manages assignments" on public.exam_assignments for all using (public.is_teacher()) with check (public.is_teacher());
create policy "students read own assignments" on public.exam_assignments for select using (student_id=auth.uid());
create policy "teacher reads all sessions" on public.exam_sessions for select using (public.is_teacher());
create policy "students read own sessions" on public.exam_sessions for select using (student_id=auth.uid());
create policy "teacher reads all answers" on public.exam_answers for select using (public.is_teacher());
create policy "students read own answers" on public.exam_answers for select using (exists(select 1 from public.exam_sessions s where s.id=session_id and s.student_id=auth.uid()));
create policy "teacher reads and reviews violations" on public.violation_logs for all using (public.is_teacher()) with check (public.is_teacher());
create policy "students read own violations" on public.violation_logs for select using (exists(select 1 from public.exam_sessions s where s.id=session_id and s.student_id=auth.uid()));

-- Student answers and timing are changed through these server-side RPCs only.
revoke insert, update, delete on public.exam_sessions from authenticated;
revoke insert, update, delete on public.exam_answers from authenticated;
revoke insert, update, delete on public.violation_logs from authenticated;

create or replace function public.start_exam(p_exam uuid) returns uuid
language plpgsql security definer set search_path=public as $$
declare v_session uuid; v_first uuid;
begin
  if not exists(select 1 from public.exam_assignments a join public.exams e on e.id=a.exam_id where a.exam_id=p_exam and a.student_id=auth.uid() and e.status='published') then raise exception 'Exam is not assigned or published'; end if;
  select id into v_first from public.exam_sections where exam_id=p_exam and enabled order by position limit 1;
  if v_first is null then raise exception 'This exam has no active sections'; end if;
  insert into public.exam_sessions(exam_id,student_id,active_section_id) values(p_exam,auth.uid(),v_first)
    on conflict(exam_id,student_id) do nothing returning id into v_session;
  if v_session is null then select id into v_session from public.exam_sessions where exam_id=p_exam and student_id=auth.uid(); end if;
  return v_session;
end $$;

create or replace function public.start_section(p_session uuid, p_section uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare s public.exam_sessions; sec public.exam_sections; v_now timestamptz:=clock_timestamp();
begin
  select * into s from public.exam_sessions where id=p_session and student_id=auth.uid() for update;
  if not found or s.status <> 'in_progress' then raise exception 'Session unavailable'; end if;
  if s.active_section_id <> p_section then raise exception 'This is not the active section'; end if;
  if s.section_started_at is null then
    select * into sec from public.exam_sections where id=p_section and enabled;
    update public.exam_sessions set section_started_at=v_now, section_deadline=v_now + make_interval(secs=>sec.duration_seconds) where id=p_session returning * into s;
  end if;
  return jsonb_build_object('started_at',s.section_started_at,'deadline',s.section_deadline,'server_now',v_now);
end $$;

create or replace function public.save_answer(p_session uuid,p_section uuid,p_question_key text,p_answer jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare s public.exam_sessions;
begin
  select * into s from public.exam_sessions where id=p_session and student_id=auth.uid() for update;
  if not found or s.status <> 'in_progress' or s.active_section_id <> p_section then raise exception 'Answer is not currently accepted'; end if;
  if s.section_deadline is null or clock_timestamp() > s.section_deadline then raise exception 'Section time has expired'; end if;
  insert into public.exam_answers(session_id,section_id,question_key,answer,updated_at) values(p_session,p_section,p_question_key,p_answer,clock_timestamp())
  on conflict(session_id,section_id,question_key) do update set answer=excluded.answer,updated_at=excluded.updated_at;
end $$;

create or replace function public.advance_section(p_session uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare s public.exam_sessions; cur public.exam_sections; nxt public.exam_sections; v_now timestamptz:=clock_timestamp();
begin
  select * into s from public.exam_sessions where id=p_session and student_id=auth.uid() for update;
  if not found or s.status <> 'in_progress' then raise exception 'Session unavailable'; end if;
  if s.section_deadline is null or v_now < s.section_deadline then raise exception 'Section time has not expired'; end if;
  select * into cur from public.exam_sections where id=s.active_section_id;
  select * into nxt from public.exam_sections where exam_id=s.exam_id and enabled and position>cur.position order by position limit 1;
  if nxt.id is null then
    update public.exam_sessions set active_section_id=null,section_started_at=null,section_deadline=null where id=p_session;
    return jsonb_build_object('finished',true);
  end if;
  update public.exam_sessions set active_section_id=nxt.id,section_started_at=null,section_deadline=null where id=p_session;
  return jsonb_build_object('finished',false,'section_id',nxt.id,'title',nxt.title,'position',nxt.position);
end $$;

create or replace function public.submit_exam(p_session uuid) returns void
language plpgsql security definer set search_path=public as $$
begin
  update public.exam_sessions set status='submitted',submitted_at=clock_timestamp() where id=p_session and student_id=auth.uid() and status='in_progress' and active_section_id is null;
  if not found then raise exception 'Exam cannot be submitted yet'; end if;
end $$;

create or replace function public.record_violation(p_session uuid,p_event text,p_details jsonb default '{}'::jsonb) returns uuid
language plpgsql security definer set search_path=public as $$
declare v_id uuid;
begin
  if not exists(select 1 from public.exam_sessions where id=p_session and student_id=auth.uid()) then raise exception 'Session not found'; end if;
  insert into public.violation_logs(session_id,event_type,details) values(p_session,p_event,p_details) returning id into v_id;
  return v_id;
end $$;

grant execute on function public.start_exam(uuid) to authenticated;
grant execute on function public.start_section(uuid,uuid) to authenticated;
grant execute on function public.save_answer(uuid,uuid,text,jsonb) to authenticated;
grant execute on function public.advance_section(uuid) to authenticated;
grant execute on function public.submit_exam(uuid) to authenticated;
grant execute on function public.record_violation(uuid,text,jsonb) to authenticated;
