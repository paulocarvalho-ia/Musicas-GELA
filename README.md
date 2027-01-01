# Cânticos GELA

App para projetar as letras dos cânticos da Mocidade Espírita Ranulfo Xavier (GELA) na TV, para todos cantarem junto.

- **Ver e projetar:** qualquer pessoa, sem login, pelo link do app.
- **Editar** (músicas, repertórios, ajustes de tela): só quem tem login de editor.
- **Instalar:** no Android e no computador, botão "Instalar app" no topo (ou menu do navegador › Instalar). No iPhone: Safari › Compartilhar › Adicionar à Tela de Início.
- **Sem internet:** depois de aberto uma vez, o app abre com a última cópia guardada no aparelho.

## Como está montado

| Parte | O que faz |
|---|---|
| `public/` | O app (página, estilo, código, ícones). É o que a Vercel publica. |
| `public/config.js` | Endereço e chave pública do banco (Supabase). |
| `supabase/instalar.sql` | Cria as tabelas, as regras de acesso e carrega as músicas. |
| `vercel.json` | Diz à Vercel para publicar a pasta `public` sem compilar nada. |

## Configuração (uma vez)

1. **Supabase:** crie um projeto, rode `supabase/instalar.sql` no SQL Editor e crie o usuário editor em Authentication › Users › Add user (marque "Auto Confirm User").
2. **Chaves:** em Project Settings › API Keys, copie o *Project URL* e a chave *publishable* (ou *anon public*) para `public/config.js`. Nunca use a chave *secret* / *service_role*.
3. **Vercel:** cada alteração no GitHub publica o app sozinha.

## Editores

Tudo pelo app, em **Ajustes › Editores** (qualquer editor pode fazer):

- **Adicionar:** digite o e-mail da pessoa e toque em Adicionar. Depois avise a pessoa para abrir o app, tocar no cadeado e escolher **Primeiro acesso ou esqueci minha senha**. Chega um link no e-mail dela para criar a senha.
- **Remover:** toque em Remover ao lado do e-mail e confirme.
- **Esqueci minha senha:** o próprio editor resolve pelo mesmo caminho do primeiro acesso.
- **Trocar a própria senha:** Ajustes › Alterar minha senha.

Os e-mails de acesso saem pelo Gmail configurado em Supabase › Authentication › Emails › SMTP Settings.
