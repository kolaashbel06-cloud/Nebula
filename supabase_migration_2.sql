-- Ulysse 1.11 : permet de retirer une image de la galerie « Mes images »
-- À coller dans Supabase > SQL Editor, puis « Run ». Peut être relancé sans danger.

drop policy if exists "messages_update_own" on public.messages;
create policy "messages_update_own" on public.messages
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
