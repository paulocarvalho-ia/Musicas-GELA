-- =====================================================================
-- Cânticos GELA: atualização 2 (administrador e convite por e-mail)
-- Só o administrador adiciona ou remove editores. Rode UMA vez no SQL Editor.
-- Pode repetir sem problema.
-- =====================================================================

alter table public.editores add column if not exists papel text not null default 'editor';
alter table public.editores drop constraint if exists editores_papel_valido;
alter table public.editores add constraint editores_papel_valido check (papel in ('admin', 'editor'));

-- O administrador (troque o e-mail se um dia precisar passar a função para outra pessoa)
insert into public.editores (email, papel) values ('paulo.c.c.lima@gmail.com', 'admin')
on conflict (email) do update set papel = 'admin';

create or replace function public.sou_admin()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.editores
    where email = lower(coalesce(auth.jwt() ->> 'email', '')) and papel = 'admin'
  );
$$;
grant execute on function public.sou_admin() to anon, authenticated;

-- Editores veem a lista; só o administrador adiciona, altera ou remove
grant select, insert, update, delete on public.editores to authenticated;
drop policy if exists "editores veem a lista" on public.editores;
drop policy if exists "editores adicionam" on public.editores;
drop policy if exists "editores removem" on public.editores;
drop policy if exists "admin adiciona" on public.editores;
drop policy if exists "admin altera" on public.editores;
drop policy if exists "admin remove" on public.editores;
create policy "editores veem a lista" on public.editores for select to authenticated using (public.sou_editor());
create policy "admin adiciona" on public.editores for insert to authenticated with check (public.sou_admin());
create policy "admin altera" on public.editores for update to authenticated using (public.sou_admin()) with check (public.sou_admin());
create policy "admin remove" on public.editores for delete to authenticated using (public.sou_admin() and papel <> 'admin');
