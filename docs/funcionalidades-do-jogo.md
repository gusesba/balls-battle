# Documentacao de Funcionalidades do Jogo

Este documento descreve o comportamento atual implementado no projeto `Balls Battle`.
Ele documenta a implementacao real dos scripts, inclusive limites, formulas e regras que hoje estao ativas no jogo.

## Visao geral do loop

O jogo alterna entre duas fases:

1. Fase de gerenciamento / loja.
2. Fase de combate automatico.

Fluxo atual:

- O jogador inicia a run com `5` vidas, `0` trofeus, `10` de gold e `0` XP.
- Na loja, o jogador compra lutadores, compra itens, compra XP, faz reroll e reorganiza o time.
- Ao iniciar o combate, o jogo monta o time do jogador a partir dos slots ativos do board e gera um time inimigo "ghost/bot" local.
- O combate ocorre sem input manual.
- Ao final do combate:
  - vitoria: `+1` trofeu
  - derrota: `-1` vida
  - empate: nenhum dos dois muda
- Depois da resolucao do round, o jogador recebe `+10` gold e `+1` XP automaticamente.
- A run termina ao atingir `10` trofeus ou perder todas as `5` vidas.

## Condicoes de vitoria e derrota

- Vitoria final da run: `10` trofeus.
- Derrota final da run: `0` vidas restantes.

## Economia: como funciona o gold

### Valor inicial

- A run comeca com `10` de gold.

### Ganho de gold

No estado atual, o gold e sempre fixo:

- `+10` gold ao fim de cada round resolvido, independente de vitoria, derrota ou empate.

### O que NAO existe hoje

Nao existe atualmente:

- bonus por vitoria
- penalidade de gold por derrota
- streak de vitorias ou derrotas
- gold por kill
- gold por juros / interest
- gold escalando com round
- gold extra por performance

### Custos atuais

- Comprar lutador: `3` gold
- Comprar consumivel: `2` gold
- Comprar XP: `3` gold
- Reroll da loja: `1` gold

### Comportamento da loja

- A loja sempre oferece `5` lutadores e `2` itens.
- Ao comprar um lutador, aquela oferta e imediatamente substituida por outra aleatoria.
- Ao comprar um item, aquela oferta e imediatamente substituida por outra aleatoria.
- Ao usar reroll, toda a loja e recriada.
- Ao fim de cada round, a loja tambem e recriada.

## XP e level do jogador

### XP atual

O XP do jogador e total acumulado da run.

O jogador ganha XP de duas formas:

- `+1` XP automaticamente ao final de cada round resolvido
- `+1` XP comprando XP na loja por `3` gold

### Tabela de levels

| Level | XP total necessario | Slots ativos no board |
| --- | ---: | ---: |
| 1 | 0 | 2 |
| 2 | 2 | 3 |
| 3 | 3 | 4 |
| 4 | 5 | 5 |
| 5 | 7 | 5 |

Observacoes:

- O level 5 e o maximo atual.
- O jogo usa `XP total`, nao XP parcial por nivel.
- Ao subir de nivel, mais slots do board sao liberados.

## Board, bench e posicionamento

### Capacidade

- Board total: `5` slots
- Bench total: `8` slots
- Slots ativos no board dependem do level do jogador

### Regras de posicionamento

- Ao comprar um lutador, o jogo tenta colocar no primeiro slot ativo livre do board.
- Se nao houver slot ativo livre no board, o jogo tenta colocar no primeiro slot livre da bench.
- Se board ativo e bench estiverem lotados, a compra falha.
- O jogador pode arrastar unidades entre board e bench.
- O jogador tambem pode trocar duas unidades de lugar.
- Nao e possivel colocar unidade em slot do board ainda bloqueado pelo level.

### Time usado no combate

- So entram no combate os lutadores que estiverem nos slots ativos do board.
- Unidades na bench nao participam do combate.
- Se nao houver nenhum lutador em slot ativo, o combate nao pode ser iniciado.

## Merge e aprimoramento de unidades

### Quando o merge acontece

O merge acontece quando uma unidade e arrastada para cima de outra unidade com:

- mesma classe
- mesmo nivel

### Regras atuais do merge

- Cada merge adiciona `+1` de `merge_xp` na unidade de destino.
- Quando `merge_xp >= 3` e a unidade ainda esta no nivel 1, ela sobe para o nivel 2.
- Depois de virar nivel 2, o `merge_xp` volta para `0`.
- O nivel maximo atual das unidades e `2`.

### O que o merge preserva

Quando duas unidades se fundem:

- o `permanent_max_hp_bonus` da unidade sacrificada e somado na unidade final
- os buffs temporarios de HP e dano ficam com o maior valor entre as duas unidades
- a unidade sacrificada e removida da run

### O que muda ao subir para nivel 2

O jogo nao da um bonus generico automatico de HP ao subir de nivel.
O ganho de poder vem principalmente de:

- aumento do `weapon_damage` por classe
- aumento da intensidade de certos efeitos por hit

## Consumiveis e buffs

Os itens atuais sao:

| Item | Efeito real implementado |
| --- | --- |
| Apple | `+20` HP no proximo combate |
| Training Sword | `+1` de dano base no proximo combate |
| Heart | `+5` HP maximo permanente |

### Regras dos itens

- Um item so pode ser comprado se houver uma unidade selecionada.
- O efeito e aplicado diretamente na unidade selecionada.
- Buffs temporarios (`Apple` e `Training Sword`) duram apenas o proximo combate.
- No final do combate, todos os buffs temporarios sao zerados.
- Buffs permanentes (`Heart`) ficam na unidade para o resto da run.

## Sinergias

### Weapon Master

A unica sinergia implementada hoje e `Weapon Master`.

Ela ativa quando o time ativo do board possui pelo menos `2` classes melee diferentes entre:

- `Sword`
- `Dagger`
- `Shield`

Efeito atual:

- multiplica o `base_damage` do time por `1.2`

Observacoes:

- A sinergia considera apenas as unidades ativas do board.
- Bench nao conta.
- O bonus e aplicado no `base_damage`, nao diretamente no `weapon_damage`.

## Atributos base compartilhados

Todo lutador entra no combate com estes valores base antes de modificadores de classe, item e round:

- `Base Health`: `50`
- `Base Damage`: `1`

A formula pratica muda por classe, mas em geral:

- melee hit: `base_damage + weapon_damage + bonus_damage`
- projectile hit do Bow: `base_damage + weapon_damage`
- hit corporal do Runner: formula propria baseada em velocidade

## Classes: funcionamento exato

## Sword

### Valores

- `weapon_damage`: nivel 1 = `1.0`, nivel 2 = `2.0`
- `on_hit_damage_gain`: nivel 1 = `+1.0`, nivel 2 = `+2.0`
- `base_rotation_speed`: `2.7`
- `max_speed`: `150`
- `radius`: `18`
- `weapon_radius`: `10`
- `orbit_distance`: `32`

### Como funciona

- E uma classe melee.
- A espada gira ao redor do corpo e acerta pelo hitbox da arma.
- Cada hit melee bem-sucedido adiciona dano permanente para aquele combate:
  - nivel 1: `+1.0` por hit
  - nivel 2: `+2.0` por hit
- Esse `bonus_damage` nao persiste para o proximo round; ele so existe dentro do combate atual.

## Dagger

### Valores

- `weapon_damage`: nivel 1 = `1.0`, nivel 2 = `2.0`
- `dagger_rotation_gain`: `1.2`
- `max_rotation_multiplier`: `4.0`
- `base_rotation_speed`: `3.5`
- `max_speed`: `160`
- `radius`: `17`
- `weapon_radius`: `8`
- `orbit_distance`: `26`

### Como funciona

- E uma classe melee.
- A cada hit melee bem-sucedido, a velocidade angular atual e multiplicada por `1.2`.
- Existe um teto de `4x` a velocidade de rotacao base.
- Como a base e `3.5`, o limite pratico e `14.0` em modulo.
- O aculo de velocidade reinicia no proximo combate.

## Bow

### Valores

- `weapon_damage`: nivel 1 = `1.0`, nivel 2 = `2.0`
- `fire_interval`: `3.0s`
- `projectile_speed`: `340`
- `projectile_radius`: `5`
- `base_rotation_speed`: `1.6`
- `max_speed`: `138`
- `radius`: `18`
- `weapon_radius` visual: `7`
- `orbit_distance` visual: `20`

### Como funciona

- Nao usa hit melee como fonte principal de dano.
- Dispara projeteis a cada `3` segundos.
- Comeca cada combate com `1` projetil por disparo.
- Comeca cada combate com `1` ricochete em parede permitido por projetil.
- Cada hit de projetil bem-sucedido aumenta em `+1` o numero de ricochetes em parede disponiveis para os proximos projeteis daquele arqueiro no mesmo combate.
- A quantidade de projeteis por disparo permanece fixa em `1`.
- O crescimento de ricochetes so dura no combate atual.

## Shield

### Valores

- `weapon_damage`: nivel 1 = `1.0`, nivel 2 = `1.5`
- crescimento por hit:
  - nivel 1: `+0.02` no multiplicador da arma por hit
  - nivel 2: `+0.04` no multiplicador da arma por hit
- limite de crescimento:
  - nivel 1: `2.0x`
  - nivel 2: `3.0x`
- `base_rotation_speed`: `2.2`
- `max_speed`: `122`
- `radius`: `19`
- `weapon_radius`: `12`
- `orbit_distance`: `22`

### Como funciona

- E uma classe melee.
- O escudo gira ao redor do corpo como arma.
- Quando acerta um inimigo com a arma, o tamanho do hitbox aumenta.
- O raio da arma parte de `12`.
- No maximo, ele chega a:
  - nivel 1: `24` de raio (`12 * 2.0`)
  - nivel 2: `36` de raio (`12 * 3.0`)

### Reflexao de dano

O `Shield` tambem tem comportamento defensivo especial:

- A reflexao acontece apenas quando o projetil encosta na arma giratoria do Shield.
- Nessa situacao, o projetil muda de time/dono.
- Se o golpe atingir o corpo do Shield, ele recebe dano normalmente.

## Runner

### Valores

- `weapon_damage`: `0.0` em todos os niveis
- `runner_speed_keep`:
  - nivel 1: `0.25`
  - nivel 2: `0.5`
- `runner_speed_growth`:
  - nivel 1: `1.1`
  - nivel 2: `1.2`
- `runner_speed_cap_multiplier`: `3.2`
- `base_rotation_speed`: `1.4`
- `max_speed`: `180`
- `radius`: `17`

### Como funciona

- Nao tem arma orbital.
- O dano vem de colisao corporal contra inimigos.
- Formula do dano por colisao:
  - `max(1.0, velocidade_atual / 90.0)`
  - no nivel 2, esse valor ainda recebe multiplicador `1.25`
- Depois de causar hit:
  - nivel 1: mantem `25%` da velocidade atual
  - nivel 2: mantem `50%` da velocidade atual
- A velocidade maxima do Runner cresce a cada hit:
  - nivel 1: multiplica por `1.1`
  - nivel 2: multiplica por `1.2`
- Existe teto de `3.2x` a velocidade maxima base.
- O crescimento de velocidade vale so no combate atual.

## Ghost / bot inimigo

Hoje o oponente e gerado localmente de forma deterministica.
Nao ha matchmaking online implementado.

### Escalonamento atual do ghost

- Seed do ghost: baseada em `run_seed`, `round_number` e `trophies`.
- XP do ghost: `min(7, (round - 1) + floor(round / 3))`
- Level do ghost: usa a mesma tabela de level do jogador.
- Tamanho do time do ghost: usa a mesma tabela de slots ativos do jogador.
- Bonus de HP do ghost por round: `3 * (round - 1)`
- Bonus de dano base do ghost por round: `0.12 * (round - 1)`
- Chance de cada unidade nascer nivel 2:
  - `clamp((round - 2) * 0.12, 0.0, 0.7)`

### Sinergia do ghost

- O ghost tambem pode ativar `Weapon Master` se o time sorteado tiver pelo menos 2 classes melee diferentes.

## Combate: regras e simulacao

## Estrutura geral

- Simulacao em passo fixo: `1/60s`
- Congelamento inicial: `3s`
- Tamanho inicial da arena: `620`
- Arena minima: `260`
- Inicio do encolhimento: `60s` de combate ativo
- Velocidade de encolhimento: `38 unidades/segundo`
- Timeout final de desempate: `90s`

## Inicio do combate

Quando o congelamento termina:

- cada lutador recebe uma velocidade inicial aleatoria entre `55%` e `82%` da velocidade maxima da classe
- a direcao inicial aponta aproximadamente para o lado inimigo, com variacao de `+-0.65 rad`
- cada lutador tambem recebe um sentido inicial aleatorio de rotacao

## Colisoes de corpo

- Colisao de corpo contra corpo e elastica.
- Nao existe dano direto de corpo para a maioria das classes.
- O `Runner` e a excecao, porque causa dano por impacto corporal.
- Aliados tambem colidem fisicamente, mas nao causam dano entre si.

## Colisoes de arma

### Melee vs personagem

- O hitbox da arma gira em torno do personagem.
- Se a arma tocar o corpo do inimigo, o jogo tenta aplicar dano.
- Existe cooldown por atacante/alvo de `0.42s` para evitar hits a cada frame.

### Weapon vs Weapon

- Quando duas armas melee inimigas se encostam:
  - a rotacao de ambas e invertida
  - ambas recebem um pequeno empurrao (`18`) em sentidos opostos

### Projetil vs arma

- Projeteis podem ricochetear em armas melee inimigas.
- Se o ricochete acontecer em um `Shield`, o projetil muda de time/dono.

## Projeteis

- Projeteis nao colidem entre si.
- Projeteis do `Bow` podem ricochetear nas paredes um numero limitado de vezes.
- Cada projetil nasce com a quantidade de ricochetes em parede que o arqueiro tinha no momento do disparo.
- Se um projetil tocar a parede sem ricochetes restantes, ele e destruido.
- Se atingirem um inimigo valido, aplicam dano e normalmente sao destruidos.
- Se acertarem a arma de um `Shield`, podem ser refletidos em vez de causar dano normal.

## Paredes da arena

- As paredes sao elasticas.
- Lutadores sempre quicam nas bordas, invertendo o componente da velocidade correspondente.
- Projeteis do `Bow` consomem `1` carga de ricochete a cada colisao com parede.

## Fim do combate

O combate termina quando:

- todos os lutadores do jogador morrem
- todos os lutadores do ghost morrem
- ambos morrem ao mesmo tempo
- ou o combate chega a `90s` e o desempate e decidido por vida restante total

Desempate aos `90s`:

- mais vida restante total = vencedor
- diferenca menor que `1.0` = empate

## Buffs temporarios de combate

Os seguintes acumuladores existem so dentro de um combate e resetam no proximo:

- bonus de dano acumulado do `Sword`
- velocidade de rotacao acumulada do `Dagger`
- quantidade de ricochetes em parede dos projeteis do `Bow`
- tamanho acumulado do `Shield`
- velocidade maxima acumulada do `Runner`
- buffs temporarios de `Apple` e `Training Sword`

## Funcionalidades disponiveis hoje

O jogo atualmente oferece:

- loop de loja + combate
- gold fixo por round
- compra de lutadores
- compra de consumiveis
- compra de XP
- reroll de loja
- board com slots desbloqueados por level
- bench com `8` slots
- drag and drop entre board e bench
- swap de unidades
- merge de unidades
- sinergia `Weapon Master`
- combate deterministico em passo fixo
- bot/ghost local escalado por round
- tela de log e detalhes da unidade selecionada

## Funcionalidades que ainda NAO existem

Para evitar ambiguidade, estas mecanicas nao estao implementadas hoje:

- streak de vitoria/derrota
- gold por kill
- interest / juros
- raridade de unidade
- classes adicionais alem de `Sword`, `Dagger`, `Bow`, `Shield` e `Runner`
- matchmaking online real
- salvamento permanente de ghosts de outros jogadores
- inventario separado de itens para usar depois
- input manual durante o combate
- buffs permanentes por kill ou por round alem do que foi descrito acima

## Observacao importante sobre seed e reproducao

A run usa um `run_seed` gerado ao abrir o jogo.
Enquanto o app continua aberto, o botao `New Run` reinicia a run reutilizando esse mesmo seed da sessao atual.
Na pratica, isso significa que, dentro da mesma abertura do jogo, a sequencia de loja/ghosts tende a se repetir.




