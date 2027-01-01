-- =====================================================================
-- Cânticos GELA: atualização 3 (acessos por pessoa, lixeira e histórico)
-- Rode UMA vez no SQL Editor (New query → colar → Run). Pode repetir sem problema.
--
-- Acessos que o convite pode dar:
--   pode_musicas      incluir e editar músicas (inclui ajuste de tamanho e colunas na TV)
--   pode_excluir      mandar músicas para a lixeira
--   pode_repertorios  criar, editar e excluir repertórios
--   pode_usuarios     convidar, alterar acessos e remover pessoas (só até o nível que ela tem)
-- O administrador tem tudo, não pode ser alterado nem removido, e é o único que
-- mexe na aparência do app, restaura músicas da lixeira ou apaga de vez.
-- =====================================================================

-- 1) Colunas novas
do $$
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'editores' and column_name = 'pode_musicas') then
    alter table public.editores
      add column pode_musicas boolean not null default false,
      add column pode_excluir boolean not null default false,
      add column pode_repertorios boolean not null default false,
      add column pode_usuarios boolean not null default false;
    -- quem já era editor continua podendo o que podia antes (músicas, exclusão e repertórios)
    update public.editores set pode_musicas = true, pode_excluir = true, pode_repertorios = true where papel <> 'admin';
  end if;
end $$;
alter table public.editores add column if not exists nome text not null default '';
alter table public.editores add column if not exists convidado_por text not null default '';
alter table public.editores add column if not exists criado_em timestamptz not null default now();

alter table public.musicas add column if not exists atualizado_por text not null default '';
alter table public.musicas add column if not exists excluida_em timestamptz;
alter table public.musicas add column if not exists excluida_por text not null default '';
alter table public.repertorios add column if not exists atualizado_por text not null default '';

-- 2) Funções de acesso
create or replace function public.tem(p text)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.editores e
    where e.email = lower(coalesce(auth.jwt() ->> 'email', ''))
      and (e.papel = 'admin' or case p
        when 'musicas' then e.pode_musicas
        when 'excluir' then e.pode_excluir
        when 'repertorios' then e.pode_repertorios
        when 'usuarios' then e.pode_usuarios
        else false end)
  );
$$;

-- quem convida só pode dar (ou mexer em quem tem) acessos que ele mesmo tem
create or replace function public.cabe(m boolean, x boolean, r boolean, u boolean)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select (not m or public.tem('musicas')) and (not x or public.tem('excluir'))
     and (not r or public.tem('repertorios')) and (not u or public.tem('usuarios'));
$$;

create or replace function public.meus_acessos()
returns json
language sql stable security definer
set search_path = public
as $$
  select coalesce((
    select json_build_object(
      'editor', true, 'admin', e.papel = 'admin', 'nome', e.nome,
      'musicas', e.papel = 'admin' or e.pode_musicas,
      'excluir', e.papel = 'admin' or e.pode_excluir,
      'repertorios', e.papel = 'admin' or e.pode_repertorios,
      'usuarios', e.papel = 'admin' or e.pode_usuarios)
    from public.editores e where e.email = lower(coalesce(auth.jwt() ->> 'email', ''))
  ), json_build_object('editor', false, 'admin', false, 'nome', '', 'musicas', false, 'excluir', false, 'repertorios', false, 'usuarios', false));
$$;
grant execute on function public.tem(text) to anon, authenticated;
grant execute on function public.cabe(boolean, boolean, boolean, boolean) to anon, authenticated;
grant execute on function public.meus_acessos() to anon, authenticated;

-- 3) Regras finas das músicas (lixeira e carimbo de quem alterou).
--    Comandos rodados aqui no SQL Editor (sem login do app) passam direto.
create or replace function public.musicas_antes()
returns trigger
language plpgsql security definer
set search_path = public
as $$
declare quem text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if coalesce(auth.jwt() ->> 'role', '') not in ('anon', 'authenticated') then return new; end if;
  if tg_op = 'INSERT' then
    if not public.tem('musicas') then raise exception 'Sem permissão para incluir músicas.' using errcode = '42501'; end if;
    new.excluida_em := null; new.excluida_por := '';
  elsif old.excluida_em is null and new.excluida_em is not null then
    if not public.tem('excluir') then raise exception 'Sem permissão para excluir músicas.' using errcode = '42501'; end if;
    new := old; new.excluida_em := now(); new.excluida_por := quem;
    return new;
  elsif old.excluida_em is not null and new.excluida_em is null then
    if not public.sou_admin() then raise exception 'Só o administrador restaura músicas.' using errcode = '42501'; end if;
    new.excluida_por := '';
  elsif old.excluida_em is not null then
    raise exception 'A música está na lixeira. Restaure antes de editar.' using errcode = '42501';
  elsif not public.tem('musicas') then
    raise exception 'Sem permissão para editar músicas.' using errcode = '42501';
  end if;
  new.atualizado_em := now(); new.atualizado_por := quem;
  return new;
end $$;
drop trigger if exists musicas_antes on public.musicas;
create trigger musicas_antes before insert or update on public.musicas for each row execute function public.musicas_antes();

create or replace function public.carimbar()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  if coalesce(auth.jwt() ->> 'role', '') in ('anon', 'authenticated') then
    new.atualizado_em := now(); new.atualizado_por := lower(coalesce(auth.jwt() ->> 'email', ''));
  end if;
  return new;
end $$;
drop trigger if exists repertorios_carimbo on public.repertorios;
create trigger repertorios_carimbo before insert or update on public.repertorios for each row execute function public.carimbar();

create or replace function public.editores_antes()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  new.email := lower(trim(new.email));
  new.nome := trim(coalesce(new.nome, ''));
  if tg_op = 'INSERT' and coalesce(auth.jwt() ->> 'role', '') in ('anon', 'authenticated') then
    new.convidado_por := lower(coalesce(auth.jwt() ->> 'email', ''));
    new.criado_em := now();
  end if;
  return new;
end $$;
drop trigger if exists editores_antes on public.editores;
create trigger editores_antes before insert or update on public.editores for each row execute function public.editores_antes();

-- 4) Regras de acesso (substituem as anteriores)
do $$
declare t text; pol record;
begin
  foreach t in array array['musicas', 'repertorios', 'ajustes', 'editores'] loop
    for pol in select policyname from pg_policies where schemaname = 'public' and tablename = t loop
      execute format('drop policy %I on public.%I', pol.policyname, t);
    end loop;
  end loop;
end $$;

grant select on public.musicas, public.repertorios, public.ajustes to anon, authenticated;
grant insert, update, delete on public.musicas, public.repertorios, public.ajustes to authenticated;
grant select, insert, update, delete on public.editores to authenticated;

-- músicas: todos leem (o app esconde as que estão na lixeira; assim a TV fica sabendo na hora quando uma música sai)
create policy "todos leem" on public.musicas for select to anon, authenticated using (true);
create policy "incluir" on public.musicas for insert to authenticated with check (public.tem('musicas'));
create policy "editar ou excluir" on public.musicas for update to authenticated
  using (public.tem('musicas') or public.tem('excluir') or public.sou_admin())
  with check (public.tem('musicas') or public.tem('excluir') or public.sou_admin());
create policy "apagar de vez" on public.musicas for delete to authenticated using (public.sou_admin());

-- repertórios
create policy "todos leem" on public.repertorios for select to anon, authenticated using (true);
create policy "criar" on public.repertorios for insert to authenticated with check (public.tem('repertorios'));
create policy "editar" on public.repertorios for update to authenticated using (public.tem('repertorios')) with check (public.tem('repertorios'));
create policy "excluir" on public.repertorios for delete to authenticated using (public.tem('repertorios'));

-- aparência do app: só o administrador
create policy "todos leem" on public.ajustes for select to anon, authenticated using (true);
create policy "admin grava" on public.ajustes for all to authenticated using (public.sou_admin()) with check (public.sou_admin());

-- usuários
create policy "editores veem a lista" on public.editores for select to authenticated using (public.sou_editor());
create policy "convidar" on public.editores for insert to authenticated
  with check (public.tem('usuarios') and papel = 'editor'
    and public.cabe(pode_musicas, pode_excluir, pode_repertorios, pode_usuarios));
create policy "alterar acessos" on public.editores for update to authenticated
  using (public.tem('usuarios') and papel = 'editor' and email <> lower(coalesce(auth.jwt() ->> 'email', ''))
    and public.cabe(pode_musicas, pode_excluir, pode_repertorios, pode_usuarios))
  with check (papel = 'editor' and email <> lower(coalesce(auth.jwt() ->> 'email', ''))
    and public.cabe(pode_musicas, pode_excluir, pode_repertorios, pode_usuarios));
create policy "remover" on public.editores for delete to authenticated
  using (public.tem('usuarios') and papel = 'editor' and email <> lower(coalesce(auth.jwt() ->> 'email', ''))
    and public.cabe(pode_musicas, pode_excluir, pode_repertorios, pode_usuarios));
