/*
  Configuração do banco de dados (Supabase).
  Cole aqui os dois valores que aparecem no Supabase em:
  Project Settings → API (ou "Connect" → "App Frameworks").
  - supabaseUrl: o "Project URL", algo como https://abcdefgh.supabase.co
  - supabaseChave: a chave "anon public" (ou "Publishable key"). Ela pode ficar aqui: é pública por natureza,
    e quem protege a edição são as regras do banco (só e-mails cadastrados como editores podem gravar).
  NUNCA cole aqui a chave "service_role" / "secret".
*/
window.GELA_CONFIG = {
  supabaseUrl: 'https://lzfnvkmzefgtmdfzpuon.supabase.co',
  supabaseChave: 'sb_publishable_mpPwa3Ek4_xqCUhFKAhU2Q_mFzWsy6d'
};
