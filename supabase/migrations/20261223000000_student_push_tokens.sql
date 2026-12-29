create table if not exists public.student_push_tokens (
  fcm_token text primary key,
  student_id uuid not null references auth.users (id) on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'other')),
  updated_at timestamptz not null default now()
);

create index if not exists student_push_tokens_student_id_idx
  on public.student_push_tokens (student_id);

alter table public.student_push_tokens enable row level security;

grant select, insert, update, delete
  on table public.student_push_tokens to authenticated;

create policy "Students can read their own push tokens"
  on public.student_push_tokens
  for select to authenticated
  using (auth.uid() = student_id);

create policy "Students can register their own push tokens"
  on public.student_push_tokens
  for insert to authenticated
  with check (auth.uid() = student_id);

create policy "Students can update their own push tokens"
  on public.student_push_tokens
  for update to authenticated
  using (auth.uid() = student_id)
  with check (auth.uid() = student_id);

create policy "Students can remove their own push tokens"
  on public.student_push_tokens
  for delete to authenticated
  using (auth.uid() = student_id);
