-- =====================================================================
-- Cânticos GELA: instalação do banco de dados no Supabase
-- Como usar: no Supabase, abra "SQL Editor" → "New query", cole TODO este
-- arquivo e clique em "Run". Pode rodar de novo sem problema: nada é duplicado.
-- =====================================================================

-- 1) Quem pode editar. Troque ou acrescente e-mails aqui (um por linha).
--    Cada e-mail também precisa ser criado em Authentication → Users → "Add user".
create table if not exists public.editores (
  email text primary key
);
insert into public.editores (email) values
  ('paulo.c.c.lima@gmail.com')
on conflict do nothing;

-- 2) Tabelas do app
create table if not exists public.musicas (
  id text primary key,
  titulo text not null,
  autor text not null default '',
  categoria text not null default 'lenta' check (categoria in ('lenta', 'agitada')),
  letra text not null default '',
  colunas smallint not null default 0,
  escala real not null default 1,
  atualizado_em timestamptz not null default now()
);
create table if not exists public.repertorios (
  id text primary key,
  nome text not null,
  data date,
  ids text[] not null default '{}',
  atualizado_em timestamptz not null default now()
);
create table if not exists public.ajustes (
  chave text primary key,
  valor jsonb
);

-- 3) Função que diz se quem está logado é editor
create or replace function public.sou_editor()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.editores
    where lower(email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;
grant execute on function public.sou_editor() to anon, authenticated;

-- 4) Regras de acesso: todos leem; só editores gravam
alter table public.editores enable row level security;
alter table public.musicas enable row level security;
alter table public.repertorios enable row level security;
alter table public.ajustes enable row level security;

grant select on public.musicas, public.repertorios, public.ajustes to anon, authenticated;
grant insert, update, delete on public.musicas, public.repertorios, public.ajustes to authenticated;
revoke all on public.editores from anon, authenticated;

-- (editores pelo app e "esqueci minha senha": ver o bloco 7 no fim do arquivo)

do $$
declare t text;
begin
  foreach t in array array['musicas', 'repertorios', 'ajustes'] loop
    execute format('drop policy if exists "todos leem" on public.%I', t);
    execute format('drop policy if exists "editores gravam" on public.%I', t);
    execute format('create policy "todos leem" on public.%I for select to anon, authenticated using (true)', t);
    execute format('create policy "editores gravam" on public.%I for all to authenticated using (public.sou_editor()) with check (public.sou_editor())', t);
  end loop;
end $$;

-- 5) Atualização em tempo real para todos os aparelhos
do $$
declare t text;
begin
  foreach t in array array['musicas', 'repertorios', 'ajustes'] loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- 6) Carga inicial: as músicas e repertórios que já estavam no app

insert into public.ajustes (chave, valor) values ('emblema', '"ambos"'::jsonb) on conflict do nothing;

insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('alem-do-veu', 'Além do Véu', 'Carol Badon e Rafael Concellos', 'lenta', 'Ahhhhh Ahhhhh Ahhhh

Olhar distante, peito vazio
Sigo compassos perdidos

Choro em silêncio, fico aflito
Sinto tua mão me alcançaaaar

Há um caminho,
Onde tudo faz sentido
Bem ao Teu lado,
Onde o fardo é mais leve
Quero segui-lo,
Eu preciso estar contigo

Te abraçar, e voar muito...

Além do mar, além do céu
Encontro um futuro bem
Além do véu, da imperfeição
Os olhos abrem vendo a imensidão
E ela me dá
Coragem pra nunca parar de
...desbravaaaaaaaaaaaaaaar

Ahhhhh Ahhhhh Ahhhh

Há um caminho,
Onde tudo faz sentido
Bem ao Teu lado,
Onde o fardo é mais leve
Quero segui-lo,
Eu preciso estar contigo

Te abraçar, e voar muito...

Além do mar, além do céu
Encontro um futuro bem
Além do véu, da imperfeição
Os olhos abrem vendo a imensidão
E ela me dá
Coragem pra nunca parar de
...desbravaaaaaaaaaaaaaaar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('amigo', 'Amigo', 'José Carlos Guimarães', 'lenta', 'Onde estiver sei que vou caminhar
Com você, meu irmão, meu amigo
Seja na terra ou nas águas do mar
Na pureza do ar com você, amigo

Onde estiver sei que vou caminhar
Com você, meu irmão, meu amigo
Na escuridão sei que a luz vai voltar
Sei que o sol vai brilhar em você, amigo

Amor, amor, que nunca vai nos separar
Amor, amor, que nunca vai nos separar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('amizade', 'Amizade', 'Marielza Tiscate', 'lenta', 'Vou te embalar no meu canto,
Criar um recanto com flores e luz
Só pra te ver assim sorrindo,
Eu vou colorindo a vida de paz

Porque eu descobri, amigo,
Que nada sou sem o teu carinho
Amigo, eu descobri, amigo,
Que nada sou sem o teu amor

Por isso vou...
Por isso vou...
Por isso vou...', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('aos-pes-do-monte', 'Aos Pés do Monte', 'Tim e Vanessa', 'lenta', 'Um sentimento me ronda
Não sei dizer, tudo é novo pra mim
Meu coração se renova
Sinto a esperança invadir o meu ser

Quero ser manso, ser limpo, ser justo
E pobre de espírito ser
Tua palavra me sonda
Me conta do Reino que espera por mim

Eu te ofereço meu pranto
As dores da alma que quer renascer

Eu ouvi tua voz
Teu falar me encantou
Quis seguir, caminhar
Quis saber pra onde vou
Eis-me aqui
Minha dor... serenou', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('as-bem-aventurancas', 'As Bem-Aventuranças', 'Tim e Vanessa', 'lenta', 'Mestre Jesus
Do alto do monte ensinou
Sua voz como um canto ecoou
Me ensine o caminho Senhor
Do Reino de Paz

Disse Jesus:
Bem-aventurados sois vós, o sal da terra
Que brilhe a vossa luz, a Luz do mundo

Bem-aventurados sois vós
Os pobres de espírito
Bem-aventurados sois vós
Que estais aflitos
Bem-aventurados sois vós
Os pacíficos

Que brilhe a vossa luz, a Luz do mundo

Bem-aventurados sois vós
Os limpos de coração
Bem-aventurados sois vós
Os que perdoam
Bem-aventurados sois vós
Os que choram

Que brilhe a vossa luz, a Luz do mundo', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('a-voz-e-a-cancao', 'A Voz e a Canção', 'Eduardo Barreto', 'lenta', 'Canta, acende o silêncio
Perfuma o momento à luz da emoção
Canta, mergulha no templo
De tudo que há dentro do teu coração

Tua voz pode ser o único livro
Que alguém pode ler e servir de abrigo
Para quem não tem mais o que esperar
Um novo sol a brilhar...

Canta, e espalha no vento
Sublimes promessas de libertação
Canta, que a gente precisa
Beber dessa água, comer desse pão

E a canção guiará a quantos vierem
Quem precisa encontrar a luz do caminho
E pra quem não tem mais com quem contar
Existe a voz que se levanta e canta, canta mais
É tua voz que se levanta e canta tanto em nós', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('brasil-terra-da-esperanca', 'Brasil, Terra da Esperança', 'Haroldo S. Mendonça', 'lenta', 'Você reclama do seu país
Mas já parou pra pensar
Que terremotos não há,
Nem vulcões, furacões
Terra abençoada pelo céu
Coração do mundo,
Dona do pão e do mel

Eu sei que a dor é grande
Mas a batalha é da gente
Plantar agora semente,
Bem cuidar dessa flor
Verdadeiramente brilhar
Nossa luz interior

E lá no céu azul, a marca da vitória,
Cruzeiro do Sul
Quem tem amor não cansa de amar o Brasil
A terra da esperança

Você reclama do seu país...

E lá no céu azul, a marca da vitória,
Cruzeiro do Sul
Quem tem amor não cansa de amar o Brasil
A terra da esperança

A terra da esperança, da esperança... Brasil.', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('brumas-das-manhas', 'Brumas das Manhãs', 'André Machado', 'lenta', 'Ah, se puderes doar, um pouquinho de ti
Um minuto que for, abra o seu coração
Para alguém abraçar
Sem ferir, se doar

E o véu que está, cobrindo o olhar
Sumirá com as brumas das manhãs
E verás um bem, infinito em nós
E verás, verás alguém
Como um irmão', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('deus-conosco', 'Deus Conosco', 'André Machado', 'lenta', 'Há quanto tempo, espera você
Uma chance por alguma chance pra ser feliz e
Aprender a crescer

Mas sem saber que aí dentro de ti
Há um mundo, universo, uma força motriz
A essência de Deus, cintilando, fluindo a existir

Ah___ah___ah!

É constante o amor, o impulso de paz
Mergulhe em seu coração, desvende o que é amar
Caminhe pelo universo, sinta na alma a amplidão
De ser a imagem de Deus, ter Jesus no coração', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('dor-e-confianca', 'Dor e Confiança', 'Allan Filho', 'lenta', 'Pés descalços mãos marcadas,
Moradores nas calçadas
Esquecidos como a própria noite

Rosto triste olhar tão raro,
Na esperança de um amparo
O silêncio mostra a própria dor

Sem perceber...
Finjo não ver e prefiro evitar
Preciso ter...
Olhos de ver e mãos de ajudar
E amar, como ele amou

Pés descalços mãos marcadas,
Jesus Cristo nas calçadas
Esquecido como a própria noite

Rosto triste olhar tão raro,
Na esperança de um amparo
O silêncio mostra a própria dor

Sem perceber...
Finjo não ver e prefiro evitar
Preciso ter...
Olhos de ver e mãos de ajudar
E amar, como ele amou

Pés descalços mãos marcadas,
Jesus Cristo nas calçadas
Esquecidos como a própria noite', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('estrela-matutina', 'Estrela Matutina', 'Marielza Tiscate', 'lenta', 'Seu coração é uma estrela matutina
Suave luz que clareia e ilumina

Olhe pra dentro de você
Descubra o brilho do amor

Acenda a sua candeia
E faz nascer uma nova manhã

E faz nascer uma nova manhã', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('filho-de-deus', 'Filho de Deus', 'Allan Filho', 'lenta', 'Mesmo que as pessoas não consigam ver a dor
Que a gente sente, a gente sente!
Mesmo que o mundo não perceba todo o amor
Que a gente sente, mesmo assim, a gente sente

No peito um grande aperto, no corpo um desconforto
Um medo e tão pouco a dizer...

Mesmo que a vontade não consiga acontecer
A gente sente, a gente sente!
Mesmo que os olhares finjam não nos perceber
A gente sente, a gente sente!
Mesmo que os lugares mudem, como não dizer?
Que a gente sente

No peito um grande aperto, no corpo um desconforto
Um medo e tão pouco a dizer...

Mesmo que a vontade não consiga acontecer
A gente sente, a gente sente!
E isso deveria ser suficiente

Mas, por trás de toda dor, sempre há uma razão!
Provação? Expiação? Reencarnação? Educação!!!
Mesmo a sofrer, preciso crer
Sou igual a você... igual a você!
Filho de Deus, igual a você!', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('mar-da-vida', 'Mar da Vida', 'Allan Filho', 'lenta', 'Ondas da vida carregam o barco
Atracado no tempo não quer navegar
Naufraga em si mesmo temendo os monstros
Que existem no mar

O monstro da morte consegue sozinho
Fazer com que barcos prefiram parar
Mas monstros não existem sequer nas mentiras
Contadas no mar

Vai... enfrenta as tormentas do além-mar
Iça as velas da coragem prá lutar
E ir além, estrelas do bem vão te guiar...

Vai... que o Cristo seja a luz em teu vogar
Que o risco não te impeça de tentar ganhar o mar
Com o instrumento que se chama amor', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('na-porta-de-damasco', 'Na Porta de Damasco', 'Allan Filho', 'lenta', 'Senhor, em Seu nome... Senhor, em Seu nome...

Eu falava às pessoas, jogava as sementes,
Plantava e colhia paz, mas sentia falta de algo mais
Eu fazia quase tudo e hoje tudo é quase nada...
Frente à obra e seu Criador, sinto não sabemos dar valor
Faltava me mudar...

E tentar me encontrar, e tentar me conhecer, Senhor
Ser mais um em Seu rebanho a caminhar
Não me cabe só falar, também cabe agir e me tornar
Um instrumento Seu a melhorar

Senhor, em Seu nome... Senhor, em Seu nome...

Eu fazia muitos planos, mas os anos seguem em frente,
E nos fazem ver quem somos... cometemos mil enganos...
Eu queria ser o leme mas agia como âncora,
Retardando o meu caminho, sou o meu próprio espinho
Faltava me mudar...

E tentar me encontrar, e tentar me conhecer, Senhor
Ser mais um em Seu rebanho a caminhar
Não me cabe só falar, também cabe agir e me tornar
Um instrumento Seu a melhorar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('noite-e-dia', 'Noite e Dia', 'Allan Filho', 'lenta', 'Vai e descobre caminhos por entre sementes
De luz banhadas de amor
E, em paz, segue em passos de fé
Sobre as pedras pontudas da dor, suave lição...

Vai, começa com o dia que se inicia a cada manhã
Vai em busca da luta mais justa,
Sentir-se capaz de seguir
Não há como falar de coragem
Sem se aceitar a existência do medo
Vai que a vida não surgiu pra ser
Um eterno segredo de Deus

Mas, quando a noite vier e o cansaço
Selar teu futuro, descansa em paz
E assim poderás repensar novas metas
Perante o escuro, buscar o amor de Deus

Mesmo com medo, acredita em ti mesmo
E descobrirás que és capaz
De mudar como o mundo, de crescer com um rumo,
De iluminar a própria paz

Que confia no poder do tempo,
Que espera o devido momento em que dirás:

Sou mais eu do que as ondas de medo
Que abalam o coração
Sou mais Deus do que as ondas de medo
Que abalam o coração

Sou mais eu do que as ondas de medo
Que abalam o coração
Sou mais Deus do que as ondas de medo
Que abalam o coração', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('quando-penso-em-jesus', 'Quando Penso em Jesus', 'Willi de Barros', 'lenta', 'Toda vez que eu penso em Jesus
Meu coração se acende no meu peito

Toda vez que eu sinto esta luz
Iluminando a minha mente e o meu corpo
Pareço flutuar
Quando penso em Jesus... eu sinto paz

Quando penso em Jesus minha alma
Se perfuma numa doce vibração

Os meus pensamentos se transformam
E eu sinto que dentro do coração
Vai surgindo, vai crescendo
Um sentimento diferente e puro
Me enchendo, me elevando
Transcendendo todas as fronteiras

E o mundo inteiro é alegria
Colorido como uma manhã de sol
Quase grito de tanta felicidade
E o meu sorriso não demora a despontar
Quando penso em Jesus só quero amar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('regeneracao', 'Regeneração', 'Allan Filho', 'lenta', 'Onde está seu sorriso?
Onde se escondeu?
Sim, eu sei, é difícil esquecer o que aconteceu,
Mas também sei que a vida nada traz sem razão
Um instante de dor numa vida de muito amor
Regeneração

Traga seu melhor sorriso, faça o melhor possível
Nada deveria lhe deter
Siga essa sua estrada, cada passo é uma jornada
Saiba encontrar a sua fé

Por onde andarás

Traga seu melhor sorriso, faça o melhor possível
Nada é capaz de lhe deter', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('sao-chegados-os-tempos', 'São Chegados os Tempos', 'Clara Gomes', 'lenta', 'Já não há lugar onde a luz não possa alcançar
Já não há um coração que não carregue o gérmen do amor
Já podemos divisar no final da estrada de luta e dor
Os olhos calmos e serenos do Senhor

E são chegados os tempos, não temos tempo a perder
Já foi lançada a semente e há tanta coisa a se fazer
Acolher corações, amar é nosso papel
Unificar as nações, erguer os olhos pro céu

Cada voz que cante a paz, cada mão que plante a caridade
Cada um de nós se faz mensageiro da felicidade
Trilharemos sempre, sim, indo ao encontro de Jesus
Nessa caminhada de luz sem fim', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('sinta', 'Sinta', 'Carol Badon, Caio Diniz, João Mattos e Rafael Concellos', 'lenta', 'Quero que sintam, o que eu sinto
Que existe esse amor
Dentro de mim
Como eu faço, e refaço
Pro amor surgir, nos corações

Eu sinto que é minha missão
Ombro a ombro, vamos juntos
Empurrando o arado de Deus
Ooooooh

Eu sei que é a nossa missão
Fazer com que essa canção
Se espelhe na Sua palavra
Guiando nossos passos
OoooOooooooOoo

Sei que é possível o rumo mudar
Se o mundo inteiro puder encontrar
Esse amor e espalhar

Quebramos barreiras com a nossa voz
Já não há mais mágoa ou ódio entre nós
Esse amor vou espalhar

É o sentimento que Paulo sentia
Ao ver novamente, mudar sua vida

É como Pedro que encontrou coragem
Em meio a tormenta, enquanto afundava
Levantou e andou sobre as águas
AaaaaaaAaaaaaAaaaaaAaaaaah

Sei que é possível o rumo mudar
Se o mundo inteiro puder encontrar
Esse amor e espalhar

Quebramos barreiras com a nossa voz
Já não há mais mágoa ou ódio entre nós
Esse amor vou espalhar

AaaaaaaaAaaaaaah
AaaaaaAaaaaaAaaaaaah
OooOoooOoooOoooooh
OooooOooooOoooooh

AaaaaaaaAaaaaaah
AaaaaaAaaaaaAaaaaaah
Esse amor vou
Eeeespaaaaaaalhar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('a-cancao-que-a-gente-fez', 'A Canção que a Gente Fez', 'Projeto Carrossel', 'agitada', 'Como nos velhos tempos de outras tantas
Que sua vontade sempre permaneça viva
E que o amor quebre qualquer barreira
Junto com teu mar

Como nos velhos tempos de outras tantas
Que seu poder esteja em suas mãos
E só dependa de ti pra exercitar

Por que te deténs de sonhar?
Saber que não pode ter medo de errar
E a vitória diante de seu olhar está

Por que te deténs de amar?
Saber que não pode viver pra odiar
E o medo já toma rumo pra outras distâncias

As dores da alma que a gente plantou
Parece que não se esquecem de nós
Mas vamos mudar, não vamos nos entregar
Esse não é o fim

Os tombos da vida que a gente levou
Parece que vem só pra rir de nós
Mas não vamos desistir, não paremos de cantar
A canção que a gente fez

O momento é hoje, encoraje o seu ser
Elevando os pensamentos, há uma voz que te chama,
Não deixe nada te deter

Amanhã será... mesmo que o dia chegue...', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('alvorada-jovem', 'Alvorada Jovem', 'Gutemberg Paschoal', 'agitada', 'Jovem, desbravador de novos mares
Depende só de seus cantares
O renascer de um mundo bom, bem melhor!

Jovem, com sangue novo e peito aberto
Será traçado um rumo certo
Guiaremos o mundo ao amor
Guiaremos o mundo ao amor!

E quando amanhecer, o sol de primavera
Desvenda a nova era em mim e em você

Jovem, desbravador de novos mares
Depende só de seus cantares
O renascer de um mundo bom, bem melhor!

Jovem, com sangue novo e peito aberto
Será traçado um rumo certo
Guiaremos o mundo ao amor
Guiaremos o mundo ao amor!

E quando amanhecer, o sol de primavera
Desvenda a nova era em mim e em você', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('apenas-amar', 'Apenas Amar', 'Denis Soares', 'agitada', 'Todo o Céu se organiza para vir nos transformar
O Cristo já nos auxilia para vida nova alçar
Ondas de atos belos podem vir de nossas próprias mãos
Sentimentos triunfantes brotam naturais, então

Vou por dentro me preparar
Pra sem rebeldia aceitar
Invencível expande o amor
Em fraternidade

E eu desejo apenas amar, e todo um mar
De afetos cativar...
Uma luz vem pra resplandecer, dentro do ser
Para ao Pai glorificar...

Amar é mais que dar e receber amor
Deixar fluir a força divina em nós
Apenas amar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('confia-e-vai', 'Confia e Vai', 'Rafael Concellos', 'agitada', 'Por que te preocupas com o dia de amanhã
Basta cada dia seu mal
Se o Pai veste os lírios do campo
Por que não há de te vestir

Agora é o momento, busca em ti a mudança
Você nada tem a temer
Se tens por incerta a luz do teu futuro
De luz a prece é tua fonte, segue em paz

Confia e vai!!
O sol lá nos montes te espera
Você é capaz
A fé move montanhas
Não olhe pra trás!
Não dá pra mudar o passado
Confia e vai,
Vai em paz!', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('conquista', 'Conquista', 'Marielza Tiscate', 'agitada', 'Mesmo que o dia chegue
Trazendo nuvens negras
Escala o monte da certeza
E lá de cima vê

Como é pequena e passageira a dor
É assim que se exercita para a vida imortal
O que é hoje tão difícil
Amanhã será... conquista

O que é hoje tão difícil
Amanhã será... conquista', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('daqui-so-se-leva-o-amor', 'Daqui só se Leva o Amor', 'Jota Quest', 'agitada', 'Viver, tudo que a vida tem pra te dar
Saber, em qualquer segundo tudo pode mudar
Fazer, sem esperar nada em troca
Correr, sem se desviar da rota
Acreditar no sorriso, e não se dar por vencido

Querer, mudar o mundo ao seu redor
Saber, que mudar por dentro pode ser o melhor
Fazer, sem esperar nada em troca
Vencer, é recomeçar
Quando o sol chegar, quando o céu se abrir
Saiba que estarei aqui

Vamos amar no presente, vamos cuidar mais da gente
Vamos pensar diferente, porque...
Daqui só se leva o amor
Daqui só se leva o amor
Daqui só se leva o amor', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('depende-de-voce', 'Depende de Você', 'Ariovaldo Filho', 'agitada', 'Amigo, brilha o sol além de sua janela
Perceba ao seu redor o quanto a vida é bela
Acenda em você o brilho que dormita
Liberte as asas e voe ao encontro do mais puro amor
Abrace o infinito...

Desperte para a luz, deixe o amor brotar,
Frutificar de vez que a vida é muito mais
Depende de você querer acreditar
Que pode ser feliz e, enfim, se libertar

Cha la lá, chalalá ôôô
Cha la lá, chalalá ôôô', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('diga-a-si-mesmo', 'Diga a Si Mesmo', 'Autor Desconhecido', 'agitada', 'Diga a si mesmo que você mudou de vez
Que plantou a fé como um grão de mostarda
No solo do coração

Diga pra vida que você cansou de sofrer
Homem de fé se tornou confiante
No gigante amor de Deus

Tenha esperança no dia de amanhã
Siga em paz, sempre em frente
Diga bem forte pro que te aflige
Que Deus é contigo

Diga a montanha para sair daí
Que certamente ela sairá
Diga ao problema que tua fé é grande
Que Deus é maior ainda

E é contigo', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('eu-livre', 'Eu-Livre', 'Denis Soares', 'agitada', 'Suave embalo de uma vida que volta às provas do amor
Se renova como linda flor que quer se regenerar
E se não sabe o que mais virá, sabe que o tempo a protegerá

Em torno de tantas escolhas estradas pra se trilhar
O que a vida tem de certo? O que de novo mostrará?
Sente por dentro vontade de amar e de viver sorrindo, de se libertar

Sigo os caminhos que escolhi, sei que me prendo ao que sou
E que estou pronto pra crescer expandir os limites de amar
Cada virtude que eu colhi, fruto do tempo de existir
Me determino e vou lutar: Eu-livre! Quero continuar!

E na essência de viver e ser feliz
Sigo o compasso da beleza de encontrar
Pois cada elo que eu faço e vivo me faz
Algo sentir, muito aprender, pra continuar
A aventura de sonhar, de mais amar

Sigo os caminhos que escolhi, sei que me prendo ao que sou
E que estou pronto pra crescer expandir os limites de amar
Cada virtude que eu colhi, fruto do tempo de existir
Me determino e vou lutar: Eu-livre! Quero continuar!

Sigo em frente e vou continuar
Essa aventura de sonhar... Eu-livre!
Eu-livre!
Eu-livre!', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('e-preciso-saber-viver', 'É Preciso Saber Viver', 'Roberto e Erasmo', 'agitada', 'Quem espera que a vida, seja feita de ilusão
Pode até ficar maluco, ou morrer na solidão
É preciso ter cuidado, pra mais tarde não sofrer
É preciso saber viver

Toda pedra no caminho, você pode retirar
Numa flor que tem espinhos, você pode se arranhar
Se o bem e o mal existem, você pode escolher
É preciso saber viver

É preciso saber viver
É preciso saber viver
É preciso saber viver
Saber viver

É preciso saber viver
É preciso saber viver
É preciso saber viver
Saber viver', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('familia-universal', 'Família Universal', 'Tim e Vanessa', 'agitada', 'Em nome do Pai
Aprendo a ser forte como o sol

Em nome da Mãe
Aprendo os encantos de uma lua

Em nome do irmão
Aprendo as virtudes de um cristão

Jesus
É mãe, pai, filho, irmão celeste

Ó Mestre,
Sou um universo
Dentro do universo da família
A caminho do milênio do amor', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('flutuar', 'Flutuar', 'Grupo Arte Nascente', 'agitada', 'Sim, eu vou lembrar, dessa manhã
Sentir você chegar
Dou todo meu ser
Belo jardim prá você brotar
Sei que você nunca negou
Eu só vou te encontrar aqui, dentro de mim
Sei e só quero te dizer
Que o tempo não acabou
Voltei a te buscar

Me faça mais leve, quero flutuar
No vôo da vida, venha me levar

Sim, eu vou lembrar, dessa manhã
Sentir você chegar
Dou todo meu ser
Belo jardim prá você brotar
Sei que você nunca negou
Eu só vou te encontrar aqui, dentro de mim
Sei e só quero te dizer
Que o tempo não acabou
Voltei a te buscar

Me faça mais leve, quero flutuar
No vôo da vida, venha me levar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('forca-do-bem', 'Força do Bem', 'Grupo Bem', 'agitada', 'Me perguntam de onde vem, esse olhar firme e seguro
Quando tudo é desafio, quando tudo é tão escuro

As respostas que eu tenho, se encontram neste mundo
A certeza que eu sinto, é o meu porto-seguro

Eu me cerco, eu vigio, eu me importo, eu procuro
Persevero, acredito eu transformo este mundo

É na força do bem, que eu me apego e caminho
No poder que mantém, meu coração protegido

E não há nada, nada, nada a temer
Pois a força do bem é o maior poder', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('ja-e-tempo', 'Já é Tempo', 'James Marotta', 'agitada', 'Sem saber que um sol maior,
Brilhava sobre mim quase me perdi
Ia sem destino, mas o amor...

Não, não há lugar pra tristeza em quem sabe amar
É uma luz que nos faz sonhar, é uma alegria que nos faz chorar
E sofrer sorrindo, sem temor...

Olhe, olhe,
Olhe pro céu, já é tempo de cair o véu
De sair amando, espalhando a paz, a paz

Não, não há lugar pra tristeza em quem sabe amar
É uma luz que nos faz sonhar, é uma alegria que te faz chorar
E sofrer sorrindo, sem temor...

A paz, a paz, a paz, a paz...', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('lei-de-amor', 'Lei de Amor', 'Autor Desconhecido', 'agitada', 'Tente acreditar, o amor ainda virá
Pela reencarnação, tudo vai mudar
A família que nos cerca é aquela que escolhemos
Para a nossa evolução, isso agora entendemos

Nascer, viver, morrer
Renascer ainda, progredir sempre
Tal é a lei

Nascer, viver, morrer
Renascer ainda, progredir sempre
Tal é a lei', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('livro-imortal', 'Livro Imortal', 'Denis Soares', 'agitada', 'Logo ao acordar pode notar
Que tantas coisas estão fora do lugar
Estende a mão e ganha um não
Ou um olhar de pura incompreensão

Vontade de se transformar
Mas a descrença tenta te desanimar
Boa intenção no coração
Então é hora de pensar...

Se você deixar que o mundo te iluda
E o faça pensar que é normal

E esquecer que há vida além
Como se tudo fosse a vida material

Ah! Veja como é bom saber que essa vida há de ser
Mera página escrita em um livro imortal
E se pra sempre eu vou viver hora é de perceber
Que as coisas desse mundo se explicam no final

Ah! Não se perca na ilusão de querer ter a razão
O que vale nessa vida está dentro do coração
Mais do que ter opinião é tão bom poder deixar
Que as nossas atitudes possam tudo transformar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('novo-rumo', 'Novo Rumo', 'Marcelo Manga', 'agitada', 'Vem fazer um mundo diferente
Por toda a parte, em cada olhar
Realizar seu sonho mais bonito
Espalhando pelo ar
Alegria e Paz

Vem sentir a vida convidando
A cada instante, a ser feliz
Notar então que é sempre possível
Romper com a escuridão
Do medo e da dor

Bem-aventurados pelo simples fato de estar transformando
Seu caminho pra melhor
E a sua voz então irá cantar

Que está sempre a mudar mesmo que sem perceber
Redescobrindo seu interior
Está sempre a mudar mesmo que sem perceber
Quem acredita no amor
Dando um novo rumo para o seu viver

Vem fazer um mundo diferente...

Que está sempre a mudar mesmo que sem perceber
Redescobrindo seu interior
Está sempre a mudar mesmo que sem perceber
Quem acredita no amor
Dando um novo rumo para o seu viver

Vem fazer um mundo diferente...', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('nos', 'Nós', 'Denis Soares', 'agitada', 'Olha pra mim, vou te dizer
O quanto eu gosto de estar junto a você
Olha pra mim, deixa eu falar
Que esse abraço faz minh''alma voar

Juntos até o fim, eu quero sim
Te ver sorrir, sem preocupar

Farei que seja assim, perto de mim
Pra nunca mais fazer você chorar

Olha pra mim vou te contar
Que a muitas vidas aprendo a amar
Sei que errei, te fiz sofrer
Mas os meus olhos não podem esconder

O que eu sinto aqui em meu coração
Amigo eu fiz essa canção
Toda vez que eu cantar vou me lembrar
Pra nunca mais fazer você chorar
Pra nunca mais fazer você chorar
Pra nunca mais fazer você chorar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('o-amor-de-jesus', 'O Amor de Jesus', 'Diamantes de Poeira - Ariovaldo Filho', 'agitada', 'Olha a manhã que brilha na janela
Este sol de Deus é luz
De amor em seu coração

Olha o que Deus te deu de presente
Diamantes de poeira flutuando
Em raios de luz

Vamos louvar a Deus
E agradecer a tudo
O novo dia amanheceu

Nos levantar agora
Sair ao mundo hoje
Testificar o amor

O amor de Jesus
O amor de Jesus', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('o-essencial', 'O Essencial', 'Carlos Faria Jr.', 'agitada', 'Toda magia do amor está no próprio ser
Em acordar e ver o dia nascer
Pensando no bem, num mundo feliz
O essencial da vida é a sabedoria para conduzi-la
Fazer de cada dia um dia de paz, um dia feliz

Todo bem que se possa fazer
Se deve fazer sem hesitação

Dar sem pensar em receber
O amor sempre presente em cada coração

Esse caminho leva o homem
Que busca a verdade, a encontrar a paz
A fraternidade ajuda a construir
Um mundo mais irmão

Todo bem que se possa fazer
Se deve fazer sem hesitação

Dar sem pensar em receber
O amor sempre presente em cada coração

Esse caminho leva o homem
Que busca a verdade, a encontrar a paz
A fraternidade ajuda a construir
Um mundo mais irmão, mais irmão', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('para-sempre-em-meu-coracao', 'Para Sempre em Meu Coração', 'Willi de Barros', 'agitada', 'Nem se eu pudesse ter o pôr do sol...
A lua ou as estrelas, toda natureza
Nem se eu tivesse todo ouro
E não tivesse um amigo... Nada teria

Pois quando eu começasse a me sentir sozinho
Quem é que me consolaria?
Mas Deus é bom botou você em meu caminho
Pra que não me falte alegria...

Você vai estar...
Para sempre dentro do meu coração
Vou lembrar de nós...
Sempre que alguém contar esta canção

Nem se eu soubesse muitas palavras...
Nem se eu as transformasse em poesia
Não diria tudo o que há pra dizer...
A inspiração de certo faltaria

Mas se algum dia me faltar o seu abraço?
Não será triste a saudade
Pois sei que nos encontraremos no espaço
Meu amigo de verdade...

Você vai estar...
Para sempre dentro do meu coração
Vou lembrar de nós...
Sempre que alguém contar esta canção', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('pense-ja-no-amanha', 'Pense Já no Amanhã', 'André Bezerra', 'agitada', 'O que você está fazendo agora?
Pense já no amanhã!
A vida passa, não demore, encontre sua direção...
Se você quiser mudar o mundo, só depende de você...
Deixar fluir o que vem lá do fundo do coração

É hora de mudar, de encontrar a direção,
De tentar abrir as portas do seu coração,
De tentar mudar o mundo através do amor,
Demonstrar que a juventude tem o seu valor

Tem o seu valor ô ô

O que você está fazendo agora?
Pense já no amanhã!
A vida passa, não demore, encontre sua direção...
Se você quiser mudar o mundo, só depende de você...
Deixar fluir o que vem lá do fundo do coração

É hora de mudar, de encontrar a direção,
De tentar abrir as portas do seu coração,
De tentar mudar o mundo através do amor,
Demonstrar que a juventude tem o seu valor

Tem o seu valor ô ô', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('pra-melhorar', 'Prá Melhorar', 'André Pirola', 'agitada', 'O telefone toca, você não quer atender
A carta já chegou, você não quis abrir pra ler
O filme tá na tela, você não parou pra ver
A vida tá passando e você não quer viver

Pra melhorar, sintonizar o coração
Nas ondas do amor e da razão
Tem que estudar e praticar
Jesus tá nos chamando meu irmão

Nascendo e renascendo, viajando a viver
Com fé vou transportando as montanhas do sofrer
Aproveitar as oportunidades pra valer
Pois quanto mais eu erro mais eu volto pra aprender

Pra melhorar, sintonizar o coração
Nas ondas do amor e da razão
Tem que estudar e praticar
Jesus tá nos chamando meu irmão

Pra melhorar, sintonizar o coração
Nas ondas do amor e da razão
Tem que estudar e praticar
Jesus tá nos chamando meu irmão', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('segue-o-sol', 'Segue o Sol', 'Marcelo Daimom', 'agitada', 'Desperto com um sorriso
Em cada amanhecer, de um novo dia
Faço o que preciso
Para sempre estar, em pura sintonia

Há dias em que o mundo
Parece te mostrar, que tudo é tão difícil
Por mais que você lute
Tem sempre que enfrentar, a tantos desafios

Mas foi Jesus quem me ensinou
Que nascemos de novo pra encontrar o amor

Segue o sol, Segue o sol
Minha vida sempre segue o sol
Segue o sol, Segue o sol
Minha vida sempre segue', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('ser-crianca', 'Ser Criança', 'Allan Filho/Carlos Alexandre/Gustavo Novaes', 'agitada', 'Tudo que envolve meu caminho é sinal de esperança
Mesmo quando caio me permito reerguer o coração

Pois então, como uma criança aprendendo a lição,
Correndo os mesmos riscos, não teme o crescer,
Faz seu novo dia e deixa acontecer... sua alegria é viver

Tudo que envolve minha vida é procura de harmonia
Mesmo quando surge a tristeza não me deixo abater

Sendo assim, quero ser criança sem medo de mim,
Quero entrar na dança e nada temer,
Fazer meu novo dia e ver acontecer...
Toda a alegria de viver em paz

Tudo que envolve meu caminho é sinal de esperança
Mesmo quando surge a tristeza não me deixo abater

Pois então, como uma criança aprendendo a lição,
Correndo os mesmos riscos, não teme o crescer,
Faz seu novo dia e deixa acontecer... sua alegria é viver

Toda a alegria de viver em paz', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('sorriso-de-esperanca', 'Sorriso de Esperança', 'Marielza Tiscate', 'agitada', 'Ah, faz da tua vida um sorriso de esperança
Sorria, sorria...
E alegre aqueles que apenas têm
Lágrimas de dor para mostrar

E, com a tua voz, segue em frente o caminho
E canta, e canta...
Para quem não vê razão mais pra cantar
Mostra a estes que o amanhã será melhor

Será feliz, se houver sorriso, se houver
Canção, coragem e fé

Sorria, sorria, e canta, e canta', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('te-encontrei', 'Te Encontrei', 'Carol Badon, Gustavo Garcia e Rafael Concellos', 'agitada', 'Quero estar onde a luz está
Quero pertencer ao Teu caminhar
Quero conhecer esse alvorecer OooOooooh

Vou buscar me reinventar
Poder refletir Tua forma de amar
Quero construir esse novo ser em mim

Como chegar assim tão longe
Como sentir o Teu cuidado
Ainda me sinto tão pequeno
Quero seguir o Teu chamado

E eu busquei
Pelos montes escalei, meus medos eu enfrentei
Meus medos eu enfrentei
Pra finalmente chegar

Te encontrei
O amor que sempre busquei
Estava aqui dentro e eu sei
Em Teus braços é o meu lugar

Quero estar onde a luz está...

E eu busquei
Pelos montes escalei, meus medos eu enfrentei
Meus medos eu enfrentei
Pra finalmente chegar

Te encontrei
O amor que sempre busquei
Estava aqui dentro e eu sei
Em Teus braços é o meu lugar

Meu lugar, Meu lugar
Meu lugar, Meu lugar
Meu lugar
Em Teus braços é o meu lugar', 0, 1.0) on conflict do nothing;
insert into public.musicas (id, titulo, autor, categoria, letra, colunas, escala) values ('voo-vento-e-luz', 'Vôo / Vento e Luz', 'Joelson Queiroz / Maurício Soares e Oscar Weiss', 'agitada', 'Talvez um dia a gente possa navegar um mar... ah...
De luz e cor, e ser a esperança de um amanhecer... ah...
Olhar o céu, e ver que o universo é sempre um grande mar...
Notar que as estrelas sempre vão brilhar...
E ser livre, voar... livre, voar... livre... e voar... ah... ah... ah...
Pisar no azul em busca de um lugar onde raie o sol... ah...
Cortar os céus, sentir um rio de luzes a escorrer no ar... ah...
E refletir no mar, no universo, os olhos de Jesus...
Traçar um grande vôo muito além da dor...
E ser livre, voar... livre, voar... livre... e voar... ah... ah... ah... ah...

Ouça o vento na folhagem,
Veja a luz do sol e a lua
Pra viver em paz na terra,
Temos que tentar sorrir, e não
Ligar mais pra tristeza
No caminho sempre há pedras
Não sentir mais o abandono,
Reunir e cantar pra Jesus

O sol conduz à paz e a ser feliz
Sem ter por que pedir
Mais que o vento e a luz, Jesus...
Jesus...

O sol conduz à paz e a ser feliz
Sem ter por que pedir mais que o...
Vento e a luz', 0, 1.0) on conflict do nothing;

insert into public.repertorios (id, nome, data, ids) values ('rep-mw6q7dpbbsu6', '07/11', '2026-11-07'::date, array['pra-melhorar', 'eu-livre', 'diga-a-si-mesmo', 'conquista', 'forca-do-bem', 'alem-do-veu', 'deus-conosco', 'dor-e-confianca']::text[]) on conflict do nothing;
insert into public.repertorios (id, nome, data, ids) values ('rep-mwgqo30e1zzf', '14/11', '2026-11-14'::date, array['pra-melhorar', 'apenas-amar', 'daqui-so-se-leva-o-amor', 'lei-de-amor', 'diga-a-si-mesmo', 'eu-livre', 'sinta', 'brasil-terra-da-esperanca', 'mar-da-vida']::text[]) on conflict do nothing;

-- 7) Editores pelo app e "esqueci minha senha"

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

-- 8) Administrador e convite por e-mail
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

-- 9) Acessos por pessoa, lixeira e histórico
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

-- 10) Cada pessoa muda o próprio nome pelo app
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

-- Pronto. Confira em Table Editor: musicas (47 linhas) e repertorios.
