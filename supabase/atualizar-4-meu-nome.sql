-- =====================================================================
-- Cânticos GELA: atualização 4 (cada pessoa muda o próprio nome pelo app)
-- Rode UMA vez no SQL Editor (New query → colar → Run). Pode repetir sem problema.
-- =====================================================================
create or replace function public.mudar_meu_nome(n text)
returns boolean
language plpgsql security definer
set search_path = public
as $$
declare quem text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if quem = '' or length(trim(coalesce(n, ''))) = 0 then return false; end if;
  update public.editores set nome = left(trim(n), 60) where email = quem;
  return found;
end $$;
revoke execute on function public.mudar_meu_nome(text) from public, anon;
grant execute on function public.mudar_meu_nome(text) to authenticated;
