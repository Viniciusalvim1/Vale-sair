-- =====================================================================
-- Vale Sair? · Noite simulada (dados de demonstração)
--
-- Simula uma sexta-feira inteira em Belo Horizonte, das ~19h até "agora":
-- 20 pessoas fictícias circulando entre os lugares, cada uma com seu
-- roteiro de "tô aqui", e o que essa circulação gera no app:
--
--   * Pulsos que contam a história de cada lugar ao longo da noite
--     (o happy hour que enche e esvazia, o show que lota, a balada que
--     só pega fogo tarde, a fila do espaguete no fim da noite)
--   * confirmações "continua assim" de quem estava no lugar naquela hora
--   * reações de quem estava lá e de amigos das Turmas
--   * conversas nas Salas, com respostas "oficiais" de gestores (demo)
--   * 4 Turmas e 4 Chamas: dois encerrados (com o resultado da noite),
--     dois abertos, com votos de convidados que votaram pelo link
--   * notificações com o horário em que aconteceram
--
-- Linha do tempo (minutos antes da execução do script):
--   270  happy hour começa no Mercado Novo; Bar do Museu abre tranquilo
--   225  fila no Cine Theatro Brasil para o show
--   190  roda de samba começa na Casa do Samba Resenha
--   165  portões da BeFly Hall abrem com fila de 40 minutos
--   160  Mercado Novo lota: "só em pé"
--   125  cai uma chuva rápida; todo mundo se esconde no Mercado Novo
--   110  abertura no palco da BeFly; Turma decide ir para A Obra
--    95  DJ de aquecimento na Zona, pista vazia
--    88  Casa do Samba lota
--    60  show principal da BeFly; show do Cine Theatro termina
--    20  Mercado Novo fechando; banda no palco do Jack Rock
--   ~0  Zona e A Obra lotadas, BeFly no bis, fila pós-balada no Bar do Bolão
--
-- Os horários são relativos ao momento da execução: rodando às 23h30 a
-- noite começa por volta das 19h. Pulsos com mais de 2 horas já expiraram
-- e ficam só no histórico (perfil, retrospectiva); os mais novos formam o
-- retrato de "agora" no Radar.
--
-- ATENÇÃO: os lugares são reais (OpenStreetMap), mas movimento, fila,
-- mensagens e gestores daqui são INVENTADOS. Antes de abrir o app para o
-- público, rode supabase/demo/remover-demo.sql.
--
-- Como usar: rode supabase/seed.sql antes e cole este arquivo no SQL
-- Editor do Supabase. Pode rodar de novo quando quiser: a atividade das
-- últimas 6 horas das contas de demonstração é apagada e a noite é refeita
-- a partir do horário atual. Ele substitui a atividade criada por
-- dados-demo.sql (as contas são as mesmas, mais 12 pessoas e 2 gestores).
-- =====================================================================

do $$
declare
  v_pessoa record;
  v_id uuid;
  v_turma record;
  v_turma_id uuid;
  v_chama jsonb;
  v_chama_id uuid;
  v_criado timestamptz;
  v_encerra timestamptz;
  v_amanha_21h timestamptz :=
    (date_trunc('day', now() at time zone 'America/Sao_Paulo') + interval '1 day 21 hours')
      at time zone 'America/Sao_Paulo';
begin
  if not exists (select 1 from public.locais where slug = 'a-obra') then
    raise exception 'Rode antes o supabase/seed.sql: os lugares de Belo Horizonte não estão no banco.';
  end if;

  drop table if exists noite_pessoas, noite_roteiro;

  -- -------------------------------------------------------------------
  -- 1) Elenco. E-mails @demo.valesair.invalid: o domínio .invalid nunca
  --    recebe e-mail e é o que remover-demo.sql apaga.
  -- -------------------------------------------------------------------
  create temp table noite_pessoas (
    username text primary key,
    email text not null,
    nome text not null,
    regiao text,
    bio text,
    id uuid
  );
  insert into noite_pessoas (username, email, nome, regiao, bio) values
    ('julia', 'julia@demo.valesair.invalid', 'Júlia Ramos', 'Savassi', 'Samba no sábado, pista na sexta.'),
    ('leo', 'leo@demo.valesair.invalid', 'Leo Martins', 'Centro', 'Se tem banda ao vivo, eu tô.'),
    ('gi.costa', 'gi@demo.valesair.invalid', 'Gi Costa', 'Santa Tereza', 'Começo no boteco, termino na pista.'),
    ('rafa.souza', 'rafa@demo.valesair.invalid', 'Rafa Souza', 'Padre Eustáquio', 'Fígado com jiló é patrimônio.'),
    ('bia.andrade', 'bia@demo.valesair.invalid', 'Bia Andrade', 'Savassi', 'Show bom é show lotado.'),
    ('caio.freitas', 'caio@demo.valesair.invalid', 'Caio Freitas', 'Carmo', 'Rock, chopp e mesa perto do palco.'),
    ('nanda.lima', 'nanda@demo.valesair.invalid', 'Nanda Lima', 'Centro', 'Teatro cedo, pista depois.'),
    ('duda.p', 'duda@demo.valesair.invalid', 'Duda Pereira', 'Santa Efigênia', 'Onde tem roda, tem eu.'),
    ('thiago.m', 'thiago_m@demo.valesair.invalid', 'Thiago Moreira', 'Funcionários', 'Happy hour é compromisso.'),
    ('lari.alves', 'lari_alves@demo.valesair.invalid', 'Larissa Alves', 'Santa Efigênia', 'Pagode e cerveja gelada.'),
    ('pedro.h', 'pedro_h@demo.valesair.invalid', 'Pedro Henrique', 'Centro', 'Mercado Novo é minha segunda casa.'),
    ('mari.santos', 'mari_santos@demo.valesair.invalid', 'Mari Santos', 'Sion', 'Fila de show não me assusta.'),
    ('vini.r', 'vini_r@demo.valesair.invalid', 'Vini Rocha', 'Savassi', 'Indeciso profissional.'),
    ('camila.t', 'camila_t@demo.valesair.invalid', 'Camila Teixeira', 'Lourdes', 'MPB e samba, nessa ordem.'),
    ('gabriel.n', 'gabriel_n@demo.valesair.invalid', 'Gabriel Nunes', 'Savassi', 'Chego cedo pra pegar grade.'),
    ('isa.mendes', 'isa_mendes@demo.valesair.invalid', 'Isa Mendes', 'Santa Tereza', 'Clube da Esquina no fone, Santa Tê no coração.'),
    ('lucas.b', 'lucas_b@demo.valesair.invalid', 'Lucas Barbosa', 'Floresta', 'Do boteco à pista em uma noite.'),
    ('carol.f', 'carol_f@demo.valesair.invalid', 'Carol Fonseca', 'Centro', 'Maletta de sexta, sempre.'),
    ('fe.oliveira', 'fe_oliveira@demo.valesair.invalid', 'Fernanda Oliveira', 'Sion', 'Burger, pastel e boa conversa.'),
    ('joao.v', 'joao_v@demo.valesair.invalid', 'João Victor', 'Santa Efigênia', 'A noite só acaba no espaguete.'),
    -- gestores fictícios: "(demo)" no nome porque os lugares são reais e
    -- as mensagens deles aparecem como "oficial" na Sala
    ('aobra.demo', 'aobra@demo.valesair.invalid', 'A Obra (demo)', null, null),
    ('befly.demo', 'befly@demo.valesair.invalid', 'BeFly Hall (demo)', null, null),
    ('casadosamba.demo', 'casadosamba@demo.valesair.invalid', 'Casa do Samba (demo)', null, null);

  -- Contas (o gatilho do banco cria perfil e preferências). O id é buscado
  -- pelo e-mail porque o username pode ganhar sufixo se já existir. Os oito
  -- primeiros e A Obra usam os mesmos e-mails de dados-demo.sql.
  for v_pessoa in select * from noite_pessoas loop
    select id into v_id from auth.users where email = v_pessoa.email;
    if v_id is null then
      v_id := gen_random_uuid();
      insert into auth.users (
        instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
        confirmation_token, recovery_token, email_change_token_new, email_change
      ) values (
        '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
        v_pessoa.email,
        extensions.crypt(encode(extensions.gen_random_bytes(18), 'base64'), extensions.gen_salt('bf')), now(),
        '{"provider": "email", "providers": ["email"]}'::jsonb,
        jsonb_build_object('nome', v_pessoa.nome, 'username', v_pessoa.username),
        now(), now(), '', '', '', ''
      );
      insert into auth.identities (user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
      values (v_id, v_id::text,
              jsonb_build_object('sub', v_id::text,
                                 'email', v_pessoa.email,
                                 'email_verified', true),
              'email', now(), now(), now());
    end if;
    update noite_pessoas set id = v_id where username = v_pessoa.username;
  end loop;

  -- Perfis, privacidade e gestores
  update public.profiles p
     set bio = n.bio,
         regiao_id = (select r.id from public.regioes r where r.nome = n.regiao),
         quer_sair_ate = null
    from noite_pessoas n
   where p.id = n.id and n.bio is not null;
  update public.preferencias set pulsos_em_cenas = true, mostrar_estou_aqui = true
   where usuario_id in (select id from noite_pessoas);
  -- Leo aparece para a Turma só pela região, não pelo lugar exato
  update public.preferencias set mostrar_estou_aqui = false
   where usuario_id = (select id from noite_pessoas where username = 'leo');
  update public.locais l set responsavel_id = n.id
    from (values ('a-obra', 'aobra.demo'), ('befly-hall', 'befly.demo'),
                 ('casa-do-samba-resenha', 'casadosamba.demo')) as g (slug, username)
    join noite_pessoas n on n.username = g.username
   where l.slug = g.slug;

  -- Quem ainda está em casa e avisou a Turma que "quer sair"
  update public.profiles p set quer_sair_ate = now() + make_interval(mins => q.mins)
    from (values ('carol.f', 120), ('fe.oliveira', 150), ('pedro.h', 90)) as q (username, mins)
    join noite_pessoas n on n.username = q.username
   where p.id = n.id;

  -- -------------------------------------------------------------------
  -- Turmas (antes dos Pulsos: os amigos de Turma também reagem)
  -- -------------------------------------------------------------------
  for v_turma in
    select * from (values
      ('Os de sempre', 'Quem sai toda sexta.', 'julia',
       array['leo', 'gi.costa', 'thiago.m', 'vini.r', 'bia.andrade']),
      ('Samba de sexta', 'Roda, cerveja e saideira.', 'duda.p',
       array['lari.alves', 'camila.t', 'nanda.lima', 'julia']),
      ('Rock & cerveja', 'Banda ao vivo ou nada.', 'caio.freitas',
       array['leo', 'lucas.b', 'joao.v']),
      ('Santa Tê raiz', 'Boteco, mercado e Clube da Esquina.', 'rafa.souza',
       array['isa.mendes', 'pedro.h', 'carol.f', 'fe.oliveira'])
    ) as t (nome, descricao, criador, membros)
  loop
    select t.id into v_turma_id from public.turmas t
     where t.nome = v_turma.nome
       and t.criador_id = (select id from noite_pessoas where username = v_turma.criador);
    if v_turma_id is null then
      insert into public.turmas (nome, descricao, criador_id, created_at)
      values (v_turma.nome, v_turma.descricao,
              (select id from noite_pessoas where username = v_turma.criador), now() - interval '30 days')
      returning id into v_turma_id;
    end if;
    insert into public.turma_membros (turma_id, usuario_id, created_at)
    select v_turma_id, n.id, now() - interval '29 days'
    from noite_pessoas n where n.username = any (v_turma.membros)
    on conflict do nothing;
  end loop;

  -- -------------------------------------------------------------------
  -- 2) Limpa a noite anterior das contas de demonstração
  -- -------------------------------------------------------------------
  delete from public.pulsos where autor_id in (select id from noite_pessoas) and created_at > now() - interval '6 hours';
  delete from public.checkins where usuario_id in (select id from noite_pessoas) and created_at > now() - interval '6 hours';
  delete from public.mensagens where autor_id in (select id from noite_pessoas) and created_at > now() - interval '6 hours';
  delete from public.chamas where criador_id in (select id from noite_pessoas) and created_at > now() - interval '6 hours';
  delete from public.notificacoes where usuario_id in (select id from noite_pessoas) and created_at > now() - interval '6 hours';
  delete from public.pulso_reacoes where usuario_id in (select id from noite_pessoas) and created_at > now() - interval '6 hours';
  delete from public.pulso_confirmacoes where usuario_id in (select id from noite_pessoas) and created_at > now() - interval '6 hours';

  -- -------------------------------------------------------------------
  -- 3) Roteiro de cada pessoa ("tô aqui"). chegou/saiu em minutos atrás;
  --    saiu nulo = continua lá agora. Só um check-in vale por vez, então
  --    cada parada termina quando a próxima começa.
  -- -------------------------------------------------------------------
  create temp table noite_roteiro (username text, slug text, chegou int, saiu int);
  insert into noite_roteiro values
    ('julia', 'mercado-novo', 250, 115), ('julia', 'duke-n-duke', 115, 70), ('julia', 'a-obra', 70, null),
    ('leo', 'mercado-novo', 250, 145), ('leo', 'a-obra', 145, 70), ('leo', 'jack-rock-bar', 70, null),
    ('gi.costa', 'mercado-novo', 275, 180), ('gi.costa', 'mercado-distrital-santa-tereza', 180, 100),
    ('gi.costa', 'zona', 100, null),
    ('rafa.souza', 'mercado-central', 265, 150), ('rafa.souza', 'mercearia-lacerda', 150, 40),
    ('rafa.souza', 'bar-do-bolao', 40, null),
    ('bia.andrade', 'mercado-novo', 215, 130), ('bia.andrade', 'befly-hall', 130, null),
    ('caio.freitas', 'sindicato-do-chopp', 200, 125), ('caio.freitas', 'jack-rock-bar', 125, null),
    ('nanda.lima', 'cine-theatro-brasil', 230, 50), ('nanda.lima', 'zona', 50, null),
    ('duda.p', 'mercado-distrital-santa-tereza', 240, 190), ('duda.p', 'casa-do-samba-resenha', 190, null),
    ('thiago.m', 'mercado-novo', 240, 120), ('thiago.m', 'sindicato-do-chopp', 120, 30), ('thiago.m', 'a-obra', 30, null),
    ('lari.alves', 'mercado-novo', 200, 105), ('lari.alves', 'casa-do-samba-resenha', 105, null),
    ('pedro.h', 'mercado-novo', 140, 15),
    ('mari.santos', 'befly-hall', 170, null),
    ('vini.r', 'mercado-novo', 180, 85), ('vini.r', 'moema', 85, 40), ('vini.r', 'a-obra', 40, null),
    ('camila.t', 'cine-theatro-brasil', 230, 95), ('camila.t', 'casa-do-samba-resenha', 95, null),
    ('gabriel.n', 'befly-hall', 160, null),
    ('isa.mendes', 'bar-do-museu-clube-da-esquina', 250, 140), ('isa.mendes', 'cantina-do-lucas', 140, 50),
    ('isa.mendes', 'moema', 50, null),
    ('lucas.b', 'sindicato-do-chopp', 190, 130), ('lucas.b', 'granfinos', 130, 60), ('lucas.b', 'zona', 60, null),
    ('carol.f', 'cantina-do-lucas', 215, 20),
    ('fe.oliveira', 'albanos', 200, 100), ('fe.oliveira', 'duke-n-duke', 100, 15),
    ('joao.v', 'granfinos', 210, 25), ('joao.v', 'bar-do-bolao', 25, null);

  -- Quem está há muito tempo no mesmo lugar renovou o "tô aqui" no meio do
  -- caminho, então o check-in atual vale por pelo menos mais 45 minutos.
  -- Um INSERT por parada, em ordem: o gatilho que deixa só um check-in
  -- valendo roda no fim de cada comando e expiraria o atual se todos
  -- entrassem juntos.
  for v_pessoa in
    select n.id, l.id as local_id, r.chegou, r.saiu
    from noite_roteiro r
    join noite_pessoas n on n.username = r.username
    join public.locais l on l.slug = r.slug
    order by r.chegou desc
  loop
    insert into public.checkins (usuario_id, local_id, created_at, expira_em)
    values (v_pessoa.id, v_pessoa.local_id,
            now() - make_interval(mins => v_pessoa.chegou),
            case when v_pessoa.saiu is null
                 then greatest(now() - make_interval(mins => v_pessoa.chegou) + interval '3 hours',
                               now() + interval '45 minutes')
                 else now() - make_interval(mins => v_pessoa.saiu) end);
  end loop;

  -- -------------------------------------------------------------------
  -- 4) Pulsos: a história de cada lugar
  -- -------------------------------------------------------------------
  insert into public.pulsos (local_id, autor_id, movimento, fila_minutos, genero_id, legenda, created_at, expira_em)
  select l.id, n.id, v.movimento::public.movimento_nivel, v.fila, g.id, v.legenda,
         now() - make_interval(mins => v.min_atras), now() - make_interval(mins => v.min_atras) + interval '2 hours'
  from (values
    -- Mercado Novo: happy hour que enche, lota com a chuva e esvazia
    ('mercado-novo', 'gi.costa', 'tranquilo', 0, null, 'Happy hour começando, terceiro andar vazio', 270),
    ('mercado-novo', 'thiago.m', 'animado', 0, null, 'Chegou a galera do trabalho', 235),
    ('mercado-novo', 'bia.andrade', 'cheio', 5, null, 'Mesas acabando, vem logo', 205),
    ('mercado-novo', 'julia', 'lotado', 10, null, 'Não tem mais mesa, só em pé', 160),
    ('mercado-novo', 'pedro.h', 'lotado', 8, null, 'Choveu e todo mundo correu pra cá', 125),
    ('mercado-novo', 'vini.r', 'animado', 0, null, 'Galera indo embora pra Savassi', 100),
    ('mercado-novo', 'pedro.h', 'tranquilo', 0, null, 'Fim de festa, bancas fechando', 20),
    -- Mercados do começo da noite
    ('mercado-central', 'rafa.souza', 'animado', 0, null, 'Fígado com jiló saindo no balcão', 260),
    ('mercado-central', 'rafa.souza', 'cheio', 3, null, 'Balcão disputado, mas anda', 185),
    ('mercado-distrital-santa-tereza', 'duda.p', 'tranquilo', 0, null, 'Mesa fácil na área central', 235),
    ('mercado-distrital-santa-tereza', 'gi.costa', 'animado', 0, null, 'Cerveja artesanal e mesa livre', 150),
    -- Cine Theatro Brasil: fila, casa cheia, saída
    ('cine-theatro-brasil', 'nanda.lima', 'cheio', 15, 'mpb', 'Fila pra entrar no show', 225),
    ('cine-theatro-brasil', 'camila.t', 'lotado', 0, 'mpb', 'Casa cheia, show começou', 170),
    ('cine-theatro-brasil', 'nanda.lima', 'tranquilo', 0, 'mpb', 'Acabou o show, saída tranquila', 60),
    -- BeFly Hall: portões, abertura, show principal, bis
    ('befly-hall', 'mari.santos', 'cheio', 40, 'pop', 'Portões abriram, fila dobrando o quarteirão', 165),
    ('befly-hall', 'gabriel.n', 'lotado', 25, 'pop', 'Banda de abertura no palco', 110),
    ('befly-hall', 'bia.andrade', 'lotado', 10, 'pop', 'Show principal começou!!', 58),
    ('befly-hall', 'mari.santos', 'lotado', 0, 'pop', 'Bis! Ninguém quer ir embora', 12),
    -- Casa do Samba Resenha: a roda que cresce
    ('casa-do-samba-resenha', 'duda.p', 'animado', 0, 'samba', 'Roda começando, ainda tem mesa', 185),
    ('casa-do-samba-resenha', 'duda.p', 'cheio', 5, 'samba', 'Pagode puxando coro', 130),
    ('casa-do-samba-resenha', 'camila.t', 'lotado', 15, 'samba', 'Não cabe mais ninguém na roda', 88),
    ('casa-do-samba-resenha', 'lari.alves', 'lotado', 20, 'samba', 'Fila na porta, mas vale a pena', 38),
    ('casa-do-samba-resenha', 'duda.p', 'cheio', 10, 'samba', 'Liberou um pouco, fila andando', 7),
    -- Zona: só pega fogo tarde
    ('zona', 'gi.costa', 'tranquilo', 0, 'eletronica', 'DJ de aquecimento, pista vazia', 95),
    ('zona', 'lucas.b', 'animado', 3, 'eletronica', 'Pista esquentando', 55),
    ('zona', 'nanda.lima', 'cheio', 12, 'eletronica', 'DJ principal entrou', 22),
    ('zona', 'gi.costa', 'lotado', 20, 'eletronica', 'Lotou! Fila virando a esquina', 3),
    -- A Obra: rock no começo, funk no fim
    ('a-obra', 'leo', 'tranquilo', 0, 'rock', 'Casa abrindo, som ainda baixo', 140),
    ('a-obra', 'julia', 'animado', 3, 'indie', 'Indie na pista, clima bom', 66),
    ('a-obra', 'vini.r', 'cheio', 8, 'rock', 'Fila andando rápido', 33),
    ('a-obra', 'thiago.m', 'cheio', 12, 'funk', 'DJ virou pro funk, pista explodiu', 14),
    ('a-obra', 'julia', 'lotado', 15, 'funk', 'Lotou de vez, se for vir vem logo', 2),
    -- Jack Rock Bar: banda ao vivo
    ('jack-rock-bar', 'caio.freitas', 'tranquilo', 0, 'rock', 'Banda começa daqui a pouco', 120),
    ('jack-rock-bar', 'leo', 'animado', 2, 'rock', 'Passagem de som, já tá enchendo', 65),
    ('jack-rock-bar', 'caio.freitas', 'cheio', 5, 'rock', 'Banda no palco tocando clássicos', 17),
    -- Corredor do Centro
    ('sindicato-do-chopp', 'caio.freitas', 'animado', 0, null, 'Chopp gelado e calçada livre', 195),
    ('sindicato-do-chopp', 'lucas.b', 'cheio', 4, null, 'Calçada tomada', 175),
    ('sindicato-do-chopp', 'thiago.m', 'cheio', 6, null, 'Fila no caixa, mas anda', 110),
    ('sindicato-do-chopp', 'thiago.m', 'animado', 0, null, 'Esvaziando, todo mundo indo pra balada', 45),
    ('cantina-do-lucas', 'isa.mendes', 'animado', 0, 'mpb', 'Violão e voz no cantinho', 135),
    ('cantina-do-lucas', 'carol.f', 'cheio', 4, 'mpb', 'Maletta cheio, fila pra mesa', 80),
    ('cantina-do-lucas', 'carol.f', 'animado', 0, 'mpb', 'Ainda tem mesa no fundo', 26),
    -- Santa Tereza e Santa Efigênia
    ('bar-do-museu-clube-da-esquina', 'isa.mendes', 'tranquilo', 0, 'mpb', 'Clube da Esquina tocando baixinho', 245),
    ('mercearia-lacerda', 'rafa.souza', 'animado', 0, null, 'Galera na porta, clima bom', 145),
    ('mercearia-lacerda', 'rafa.souza', 'cheio', 0, null, 'Rua Mármore tomada', 75),
    ('granfinos', 'joao.v', 'tranquilo', 0, null, 'Cerveja a 1 grau', 205),
    ('granfinos', 'lucas.b', 'animado', 0, null, 'Mesa na calçada, clima bom', 125),
    -- Savassi e Sion
    ('albanos', 'fe.oliveira', 'cheio', 5, null, 'Pastel acabando rápido', 195),
    ('duke-n-duke', 'julia', 'animado', 4, null, 'Espera de uns 10 min pelo burger', 110),
    ('duke-n-duke', 'fe.oliveira', 'cheio', 10, null, 'Fila pro burger cresceu', 95),
    ('duke-n-duke', 'fe.oliveira', 'animado', 3, null, 'Ainda dá pra pegar mesa', 28),
    ('moema', 'vini.r', 'animado', 0, null, 'Mesas na calçada ainda livres', 82),
    ('moema', 'isa.mendes', 'cheio', 5, null, 'Encheu de repente', 45),
    -- Fim de noite
    ('bar-do-bolao', 'joao.v', 'cheio', 20, null, 'Fila grande pro espaguete', 24),
    ('bar-do-bolao', 'rafa.souza', 'lotado', 30, null, 'Galera da balada chegando em peso', 9)
  ) as v (slug, autor, movimento, fila, genero, legenda, min_atras)
  join public.locais l on l.slug = v.slug
  join noite_pessoas n on n.username = v.autor
  left join public.generos_musicais g on g.slug = v.genero;

  -- -------------------------------------------------------------------
  -- 5) Interações nos Pulsos
  -- -------------------------------------------------------------------
  -- Confirmações: quem tinha "tô aqui" no lugar enquanto o Pulso valia
  -- confirma alguns minutos depois (nunca no futuro, nunca depois de sair).
  insert into public.pulso_confirmacoes (pulso_id, usuario_id, created_at)
  select x.pulso_id, x.usuario_id, x.quando
  from (
    select p.id as pulso_id, c.usuario_id, p.expira_em, c.expira_em as saiu,
           greatest(p.created_at, c.created_at)
             + make_interval(mins => 2 + ((hashtext(p.legenda || c.usuario_id::text) % 12) + 12) % 12) as quando
    from public.pulsos p
    join public.checkins c on c.local_id = p.local_id and c.usuario_id <> p.autor_id
    where p.autor_id in (select id from noite_pessoas)
      and p.created_at > now() - interval '6 hours'
      and c.usuario_id in (select id from noite_pessoas)
  ) x
  where x.quando < least(x.expira_em, x.saiu, now())
  on conflict do nothing;

  -- Reações: quem estava no lugar (🔥 se estava cheio, ✨ se estava de boa)
  -- e parte dos amigos de Turma do autor, que acompanham de longe.
  insert into public.pulso_reacoes (pulso_id, usuario_id, tipo, created_at)
  select distinct on (x.pulso_id, x.usuario_id) x.pulso_id, x.usuario_id, x.tipo::public.reacao_tipo, x.quando
  from (
    select p.id as pulso_id, c.usuario_id,
           case when p.movimento in ('cheio', 'lotado') then 'flame' else 'spark' end as tipo,
           greatest(p.created_at, c.created_at) + interval '1 minute' as quando
    from public.pulsos p
    join public.checkins c on c.local_id = p.local_id and c.usuario_id <> p.autor_id
    where p.autor_id in (select id from noite_pessoas)
      and p.created_at > now() - interval '6 hours'
      and greatest(p.created_at, c.created_at) + interval '1 minute' < least(p.expira_em, c.expira_em, now())
    union all
    select p.id, m2.usuario_id, 'flame',
           p.created_at + make_interval(mins => 1 + ((hashtext(p.legenda || m2.usuario_id::text) % 25) + 25) % 25)
    from public.pulsos p
    join public.turma_membros m1 on m1.usuario_id = p.autor_id
    join public.turma_membros m2 on m2.turma_id = m1.turma_id and m2.usuario_id <> p.autor_id
    where p.autor_id in (select id from noite_pessoas)
      and p.created_at > now() - interval '6 hours'
      and ((hashtext(p.legenda || m2.usuario_id::text) % 3) + 3) % 3 = 0
  ) x
  where x.quando < now()
  order by x.pulso_id, x.usuario_id, x.quando
  on conflict do nothing;

  -- -------------------------------------------------------------------
  -- 6) Chamas: dois decidiram a noite, dois estão abertos agora
  -- -------------------------------------------------------------------
  for v_chama in
    select * from jsonb_array_elements('[
      {"turma": "Os de sempre", "criador": "julia", "titulo": "Onde a gente começa?",
       "criado": 300, "encerra": 255,
       "opcoes": ["mercado-novo", "mercado-central", "sindicato-do-chopp"],
       "votos": {"julia": 1, "leo": 1, "gi.costa": 1, "thiago.m": 1, "vini.r": 3, "bia.andrade": 2},
       "convidados": {"Primo do Leo": 1}},
      {"turma": "Os de sempre", "criador": "vini.r", "titulo": "Depois do Mercado, bora pra onde?",
       "criado": 160, "encerra": 40,
       "opcoes": ["a-obra", "duke-n-duke", "moema", "zona"],
       "votos": {"julia": 1, "leo": 1, "thiago.m": 1, "vini.r": 3, "gi.costa": 4},
       "convidados": {"Marina (amiga da Ju)": 2, "Rodrigo": 1}},
      {"turma": "Samba de sexta", "criador": "duda.p", "titulo": "Saideira: onde a gente termina?",
       "criado": 25, "encerra": -95,
       "opcoes": ["bar-do-bolao", "casa-do-samba-resenha", "mercearia-lacerda"],
       "votos": {"duda.p": 2, "lari.alves": 1, "camila.t": 1},
       "convidados": {"Tati": 1, "Bruno (vizinho)": 2}},
      {"turma": "Rock & cerveja", "criador": "caio.freitas", "titulo": "Amanhã: Jack Rock de novo?",
       "criado": 15, "encerra": -1200, "quando_amanha": true,
       "opcoes": ["jack-rock-bar", "a-obra"],
       "votos": {"caio.freitas": 1, "leo": 1, "lucas.b": 2},
       "convidados": {}}
    ]'::jsonb)
  loop
    v_criado := now() - make_interval(mins => (v_chama ->> 'criado')::int);
    v_encerra := now() - make_interval(mins => (v_chama ->> 'encerra')::int);
    select t.id into v_turma_id from public.turmas t
     where t.nome = v_chama ->> 'turma'
       and t.criador_id in (select id from noite_pessoas);

    insert into public.chamas (turma_id, criador_id, titulo, quando, encerra_em, created_at)
    values (v_turma_id, (select id from noite_pessoas where username = v_chama ->> 'criador'),
            v_chama ->> 'titulo',
            case when (v_chama ->> 'quando_amanha')::boolean then v_amanha_21h else v_criado + interval '30 minutes' end,
            v_encerra, v_criado)
    returning id into v_chama_id;

    insert into public.chama_opcoes (chama_id, local_id, ordem)
    select v_chama_id, l.id, o.ordem
    from jsonb_array_elements_text(v_chama -> 'opcoes') with ordinality as o (slug, ordem)
    join public.locais l on l.slug = o.slug;

    -- votos chegam aos poucos depois que o Chama é criado
    insert into public.votos (chama_id, opcao_id, usuario_id, created_at)
    select v_chama_id, o.id, n.id,
           least(v_criado + make_interval(mins => 1 + (row_number() over ())::int * 3), now(), v_encerra - interval '1 minute')
    from jsonb_each_text(v_chama -> 'votos') as v (username, ordem)
    join noite_pessoas n on n.username = v.username
    join public.chama_opcoes o on o.chama_id = v_chama_id and o.ordem = v.ordem::int;

    insert into public.votos (chama_id, opcao_id, convidado_id, convidado_nome, created_at)
    select v_chama_id, o.id, gen_random_uuid(), v.nome,
           least(v_criado + make_interval(mins => 4 + (row_number() over ())::int * 5), now(), v_encerra - interval '1 minute')
    from jsonb_each_text(v_chama -> 'convidados') as v (nome, ordem)
    join public.chama_opcoes o on o.chama_id = v_chama_id and o.ordem = v.ordem::int;

    -- o mesmo aviso que criar_chama() manda para a Turma
    insert into public.notificacoes (usuario_id, tipo, titulo, corpo, link, created_at)
    select m.usuario_id, 'chama', upper(v_chama ->> 'turma') || ' CRIOU UM CHAMA',
           (v_chama ->> 'titulo') || ' A votação termina às '
             || to_char(v_encerra at time zone 'America/Sao_Paulo', 'HH24"h"MI') || '.',
           'enquete.html?codigo=' || c.codigo, v_criado
    from public.turma_membros m
    join public.chamas c on c.id = v_chama_id
    where m.turma_id = v_turma_id and m.usuario_id <> c.criador_id;
  end loop;

  -- -------------------------------------------------------------------
  -- 7) Salas: a conversa em cada lugar movimentado
  -- -------------------------------------------------------------------
  insert into public.mensagens (local_id, autor_id, conteudo, created_at)
  select l.id, n.id, v.conteudo, now() - make_interval(mins => v.min_atras)
  from (values
    ('mercado-novo', 'thiago.m', 'Terceiro andar tá livre, subam', 238),
    ('mercado-novo', 'julia', 'Pegamos a mesa grande perto da escada', 158),
    ('mercado-novo', 'vini.r', 'Tô chegando, guarda um banco', 155),
    ('mercado-novo', 'pedro.h', 'Que chuva! Todo mundo pra dentro', 122),
    ('mercado-novo', 'lari.alves', 'Alguém tem guarda-chuva sobrando? kkk', 120),
    ('mercado-novo', 'pedro.h', 'Bancas fechando, última rodada', 18),
    ('a-obra', 'aobra.demo', 'Portas abertas! Boa noite, pessoal.', 138),
    ('a-obra', 'julia', 'Chegando agora, a fila tá como?', 70),
    ('a-obra', 'aobra.demo', 'Uns 3 minutos, tá tranquilo.', 69),
    ('a-obra', 'vini.r', 'Alguém da Turma já tá aí dentro?', 42),
    ('a-obra', 'julia', 'Tô perto do bar, vem!', 40),
    ('a-obra', 'thiago.m', 'O DJ mudou pro funk, que isso', 15),
    ('a-obra', 'aobra.demo', 'Fila de uns 12 minutos agora. Bebam água!', 12),
    ('a-obra', 'julia', 'Lotou, se for vir vem logo', 3),
    ('befly-hall', 'befly.demo', 'Portões abertos. Tragam documento com foto!', 168),
    ('befly-hall', 'gabriel.n', 'Fila tá enorme, tem entrada pela lateral?', 160),
    ('befly-hall', 'befly.demo', 'Só pela entrada principal, mas a fila anda rápido.', 158),
    ('befly-hall', 'mari.santos', 'Peguei grade!!', 140),
    ('befly-hall', 'bia.andrade', 'COMEÇOOOU', 57),
    ('befly-hall', 'mari.santos', 'Som tá perfeito hoje', 54),
    ('befly-hall', 'gabriel.n', 'Bis! Depois desse acabou?', 10),
    ('befly-hall', 'befly.demo', 'Último número da noite. Obrigado, BH!', 9),
    ('casa-do-samba-resenha', 'casadosamba.demo', 'Roda começando! Mesas por ordem de chegada.', 188),
    ('casa-do-samba-resenha', 'lari.alves', 'Ainda tem mesa?', 108),
    ('casa-do-samba-resenha', 'duda.p', 'Só em pé agora, mas vem que tá bom demais', 106),
    ('casa-do-samba-resenha', 'camila.t', 'Que roda!! Cantaram Cartola inteiro', 85),
    ('casa-do-samba-resenha', 'lari.alves', 'A fila na porta tá uns 20 min', 32),
    ('casa-do-samba-resenha', 'casadosamba.demo', 'Liberando a entrada aos poucos, fila andando.', 6),
    ('zona', 'gi.costa', 'Pista vazia, mas o som tá bom', 92),
    ('zona', 'nanda.lima', 'Saindo do Cine Theatro e indo pra cá', 55),
    ('zona', 'lucas.b', 'Chegou geral', 21),
    ('zona', 'gi.costa', 'Fila virando a esquina, quem tá fora: paciência', 2),
    ('jack-rock-bar', 'caio.freitas', 'Mesa perto do palco ainda tem', 118),
    ('jack-rock-bar', 'leo', 'Tocaram Raul, o bar inteiro cantou', 16),
    ('bar-do-bolao', 'joao.v', 'Fila de 20 min, mas o espaguete compensa', 22),
    ('bar-do-bolao', 'rafa.souza', 'Galera da balada chegando em peso', 8)
  ) as v (slug, autor, conteudo, min_atras)
  join public.locais l on l.slug = v.slug
  join noite_pessoas n on n.username = v.autor;

  -- -------------------------------------------------------------------
  -- 8) Lugares salvos, Cenas e notificações com o horário certo
  -- -------------------------------------------------------------------
  insert into public.locais_salvos (usuario_id, local_id, created_at)
  select n.id, l.id, now() - interval '10 days'
  from (values
    ('julia', 'a-obra'), ('julia', 'casa-do-samba-resenha'), ('julia', 'mercado-novo'),
    ('leo', 'jack-rock-bar'), ('leo', 'a-obra'), ('gi.costa', 'zona'), ('gi.costa', 'mercearia-lacerda'),
    ('bia.andrade', 'befly-hall'), ('mari.santos', 'befly-hall'), ('gabriel.n', 'befly-hall'),
    ('duda.p', 'casa-do-samba-resenha'), ('lari.alves', 'casa-do-samba-resenha'),
    ('camila.t', 'cine-theatro-brasil'), ('nanda.lima', 'zona'), ('thiago.m', 'sindicato-do-chopp'),
    ('vini.r', 'moema'), ('isa.mendes', 'bar-do-museu-clube-da-esquina'), ('lucas.b', 'zona'),
    ('carol.f', 'cantina-do-lucas'), ('carol.f', 'a-obra'), ('fe.oliveira', 'duke-n-duke'),
    ('fe.oliveira', 'befly-hall'), ('joao.v', 'bar-do-bolao'), ('rafa.souza', 'bar-do-bolao'),
    ('pedro.h', 'mercado-novo'), ('caio.freitas', 'jack-rock-bar')
  ) as s (username, slug)
  join noite_pessoas n on n.username = s.username
  join public.locais l on l.slug = s.slug
  on conflict do nothing;

  insert into public.cena_membros (cena_id, usuario_id)
  select c.id, n.id
  from (values
    ('samba-bh', 'duda.p'), ('samba-bh', 'lari.alves'), ('samba-bh', 'camila.t'), ('samba-bh', 'julia'),
    ('samba-bh', 'nanda.lima'), ('samba-bh', 'gi.costa'),
    ('eletronica-bh', 'gi.costa'), ('eletronica-bh', 'nanda.lima'), ('eletronica-bh', 'lucas.b'),
    ('rock-bh', 'leo'), ('rock-bh', 'caio.freitas'), ('rock-bh', 'julia'), ('rock-bh', 'thiago.m'),
    ('rock-bh', 'lucas.b'), ('rock-bh', 'joao.v'),
    ('funk-bh', 'thiago.m'), ('funk-bh', 'vini.r'), ('funk-bh', 'julia')
  ) as v (slug, username)
  join public.cenas c on c.slug = v.slug
  join noite_pessoas n on n.username = v.username
  on conflict do nothing;

  -- Os gatilhos acabaram de gerar avisos de "Pulso confirmado" e "lugar
  -- enchendo" com o horário de agora. Troca pelos avisos com o horário em
  -- que cada coisa aconteceu na noite simulada.
  delete from public.notificacoes
   where usuario_id in (select id from noite_pessoas) and tipo in ('pulso', 'movimento') and created_at = now();

  insert into public.notificacoes (usuario_id, tipo, titulo, corpo, link, created_at)
  select p.autor_id, 'pulso', 'SEU PULSO FOI CONFIRMADO',
         c.ordem || case when c.ordem = 1 then ' pessoa disse' else ' pessoas disseram' end
           || ' que a informação continua atual.',
         'aovivo.html?local=' || p.local_id, c.created_at
  from public.pulsos p
  join (select pulso_id, created_at, row_number() over (partition by pulso_id order by created_at) as ordem
          from public.pulso_confirmacoes) c on c.pulso_id = p.id
  where p.autor_id in (select id from noite_pessoas)
    and p.created_at > now() - interval '6 hours'
    and c.ordem in (1, 5, 10);

  -- "lugar enchendo": primeiro Pulso cheio/lotado da última hora, para quem salvou o lugar
  insert into public.notificacoes (usuario_id, tipo, titulo, corpo, link, created_at)
  select s.usuario_id, 'movimento',
         upper(l.nome) || case p.movimento when 'lotado' then ' LOTOU' else ' ESTÁ ENCHENDO' end,
         'Quem está lá acabou de atualizar o movimento.',
         'local.html?id=' || l.id, p.created_at
  from public.pulsos p
  join public.locais l on l.id = p.local_id
  join public.locais_salvos s on s.local_id = p.local_id and s.usuario_id <> p.autor_id
  where p.autor_id in (select id from noite_pessoas)
    and p.created_at > now() - interval '6 hours'
    and p.movimento in ('cheio', 'lotado')
    and not exists (
      select 1 from public.pulsos q
      where q.local_id = p.local_id and q.id <> p.id and q.movimento in ('cheio', 'lotado')
        and q.created_at < p.created_at and q.created_at > p.created_at - interval '1 hour'
    );

  -- o que aconteceu há mais de 1 hora já foi visto
  update public.notificacoes set lida = true
   where usuario_id in (select id from noite_pessoas) and created_at < now() - interval '1 hour';

  -- Fotos FICTÍCIAS dos lugares, geradas por IA (public/assets/img/locais).
  update public.locais set foto_url = 'assets/img/locais/' || slug || '.jpg'
   where foto_url is null or foto_url like 'assets/img/locais/%';

  drop table noite_pessoas, noite_roteiro;
end;
$$;
