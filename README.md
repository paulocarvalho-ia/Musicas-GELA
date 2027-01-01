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

## Usuários e acessos

Em **Ajustes › Usuários** (para o administrador e para quem tem o acesso "Convidar e gerenciar usuários"):

- **Convidar:** nome, e-mail e as caixinhas do que a pessoa pode fazer. Ela recebe um e-mail com o link de acesso e cria a senha ao tocar nele. O link vale por 1 hora; se vencer, use **Reenviar convite**.
- **Alterar acessos** e **Remover**, ao lado de cada pessoa.

| Acesso | O que permite |
|---|---|
| Incluir e editar músicas | Cadastrar, corrigir letras, ajustar tamanho e colunas na TV |
| Excluir músicas | Mandar músicas para a lixeira |
| Repertórios | Criar, editar e excluir repertórios |
| Convidar e gerenciar usuários | Convidar, alterar acessos e remover pessoas |

Regras: quem convida só dá os acessos que ele mesmo tem e só mexe em quem não tem mais acessos que ele; ninguém altera os próprios acessos; o administrador tem tudo e não pode ser alterado nem removido. Aparência do app e lixeira são só do administrador.

- **Lixeira** (Ajustes, só administrador): **Restaurar** ou **Apagar de vez**.
- **Última alteração:** editores veem quem mexeu por último em cada música e repertório, e quando.
- **Esqueci minha senha:** cadeado › **Primeiro acesso ou esqueci minha senha** (só para e-mails cadastrados).
- **Trocar a própria senha:** Ajustes › Alterar minha senha.
- **Trocar o próprio nome:** Ajustes › Sua conta › Seu nome no app.

Os e-mails saem pelo Gmail configurado em Supabase › Authentication › Emails › SMTP Settings.

## Tocar junto

Botão **Tocar junto** no topo e na barra da apresentação. Com ele ligado, quem está logado como editor **conduz**: troca de música, tamanho, colunas e saída aparecem em todos os aparelhos que também estão com o Tocar junto ligado, que **acompanham**. Quem liga depois entra direto na música que está sendo apresentada. O aparelho lembra a escolha (a TV pode ficar sempre ligada no modo).
