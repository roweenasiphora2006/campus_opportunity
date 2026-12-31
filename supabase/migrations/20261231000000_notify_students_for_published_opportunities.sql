create or replace function public.notify_students_for_published_opportunity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'published'
    and (tg_op = 'INSERT' or old.status is distinct from 'published') then
    insert into public.notifications (student_id, opportunity_id)
    select distinct token.student_id, new.opportunity_id
    from public.student_push_tokens as token;
  end if;

  return new;
end;
$$;

create or replace trigger notify_registered_students_on_published_opportunity
after insert or update of status on public.opportunities
for each row
execute function public.notify_students_for_published_opportunity();
