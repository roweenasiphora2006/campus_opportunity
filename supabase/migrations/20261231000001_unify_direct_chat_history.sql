-- Ensure every existing direct-message pair has one general conversation.
insert into public.direct_conversations (student_one_id, student_two_id)
select distinct scoped.student_one_id, scoped.student_two_id
from public.direct_conversations as scoped
where scoped.opportunity_id is not null
on conflict (student_one_id, student_two_id)
  where opportunity_id is null
do nothing;

-- Move opportunity-scoped message history into the pair's general conversation.
update public.direct_messages as message
set conversation_id = general.conversation_id
from public.direct_conversations as scoped
join public.direct_conversations as general
  on general.student_one_id = scoped.student_one_id
 and general.student_two_id = scoped.student_two_id
 and general.opportunity_id is null
where scoped.opportunity_id is not null
  and message.conversation_id = scoped.conversation_id;
