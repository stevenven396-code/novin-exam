alter table public.profiles
  add column if not exists teacher_code text;

create unique index if not exists profiles_teacher_code_unique
  on public.profiles (upper(teacher_code))
  where teacher_code is not null;

alter table public.profiles
  drop constraint if exists profiles_teacher_code_role_check;

alter table public.profiles
  add constraint profiles_teacher_code_role_check
  check (role = 'teacher' or teacher_code is null);
