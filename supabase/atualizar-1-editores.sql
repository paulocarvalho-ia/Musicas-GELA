-- =====================================================================
-- Cânticos GELA: atualização 1 (editores pelo app e "esqueci minha senha")
-- Rode UMA vez no SQL Editor (New query → colar → Run). Pode repetir sem problema.
-- =====================================================================

-- Editores veem, adicionam e removem editores pelo app (Ajustes → Editores)
grant select, insert, delete on public.editores to authenticated;
drop policy if exists "editores veem a lista" on public.editores;
drop policy if exists "editores adicionam" on public.editores;
drop policy if exists "editores removem" on public.editores;
create policy "editores veem a lista" on public.editores for select to authenticated using (public.sou_editor());
create policy "editores adicionam" on public.editores for insert to authenticated with check (public.sou_editor());
create policy "editores removem" on public.editores for delete to authenticated using (public.sou_editor());

-- E-mails sempre em minúsculas, para não haver duplicados
update public.editores set email = lower(trim(email)) where email <> lower(trim(email));
alter table public.editores drop constraint if exists editores_email_minusculo;
alter table public.editores add constraint editores_email_minusculo check (email = lower(trim(email)));

-- O app confere se o e-mail é de um editor antes de mandar o link de acesso
create or replace function public.email_liberado(e text)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (select 1 from public.editores where email = lower(trim(coalesce(e, ''))));
$$;
grant execute on function public.email_liberado(text) to anon, authenticated;
