# Modelos reaproveitáveis

Peças criadas nos jogos Roblox do hallisonmkb, guardadas aqui para usar nos próximos. Tudo é
**código Luau** (e alguns scripts PowerShell): não há ficheiros `.rbxm`. Os modelos são montados
por código quando o jogo arranca.

| O que procura | Onde está |
| --- | --- |
| Começar um jogo novo: o que levar, como publicar, Robux, tradução, erros a evitar | [GUIA-NOVO-JOGO.md](GUIA-NOVO-JOGO.md) |
| Tradução para inglês/espanhol, modo foto, ícones e capas | [Resgate Galáctico](#resgate-galáctico-pasta-resgategalactico), "Peças que se levam sozinhas" |
| Caçadores com IA, chefes, animais importados, loja com Robux, zoo, mundo por código | [Resgate Galáctico](#resgate-galáctico-pasta-resgategalactico), "Sistemas que vêm em conjunto" |
| Insetos feitos por código, ovos, fazenda, níveis | [Insetos](#insetos-e-cenário) |
| Montanhas, muro e mapa de zonas | [Como usar o cenário](#como-usar-o-cenário-montanhas-e-muro) |
| Limpar backdoors depois de usar a Toolbox | `Ferramentas/LimpezaScripts.luau` |

Estas pastas são **cópias**: a versão oficial de cada jogo está no seu repositório. Quando algo
melhorar num jogo, copiar de novo para aqui.

| Origem | Repositório | Última cópia |
| --- | --- | --- |
| Insetos (`roblox-kit-base`) | https://github.com/hallisonmkb/RobloxInsetos | 24/11/2026 (commit 31f5619) |
| Resgate Galáctico | https://github.com/hallisonmkb/RobloxResgateGalactico | 30/11/2026 (commit 0a727c9) |

---

# Insetos e cenário

## Conteúdo

| Pasta / ficheiro | O que é |
| --- | --- |
| `Insetos/Models/Parts.luau` | Peças básicas para montar modelos (esferas, cilindros, juntas Motor6D, pivô). Os outros modelos precisam dele. |
| `Insetos/Models/Formiga.luau` | Formiga-de-fogo (cabeça e tórax avermelhados, gáster escuro, antenas cotoveladas, mandíbulas). |
| `Insetos/Models/Pulgao.luau` | Pulgão verde (corpo em pera, olhos vermelhos, antenas compridas, sifúnculos). |
| `Insetos/Models/MosquitoTigre.luau` | Mosquito-tigre (preto com riscas brancas, patas às faixas, asas que batem). |
| `Insetos/Models/Gafanhoto.luau` | Gafanhoto (patas de saltar enormes, asas dobradas). |
| `Insetos/Models/Ovo.luau` | Posturas de ovos realistas: `Pulgao` (cacho amarelo), `Formiga` ("grãos de arroz" creme), `Mosquito` (jangada castanha), `Gafanhoto` (casulo de terra), `Unico` (ovo grande). |
| `Insetos/Models/Ninhos.luau` | Ninhos: `Folha`, `Formigueiro` (monte em cone onde se sobe a andar), `Poca` (água com juncos), `Toca` (terra remexida). |
| `Insetos/ZoneEnemy.luau` | O "cérebro" dos insetos: dormir/passear sozinhos, acordar com ovos na zona, perseguir quem leva ovos (até fora da zona, nunca em zonas seguras), voar, pousar, saltar e animar patas, antenas e asas. `ZoneEnemy.pet(...)` faz um inseto pacífico passear numa área (fazenda). |
| `Insetos/Config.exemplo.luau` | Config completa do jogo dos insetos: `Enemies`, `Insetos` (ovos), `Ovos`, `Fazenda`, `Progressao`, `Descanso`. |
| `CicloOvos/Ovos.luau` | Ninhos e posturas em cada zona; pegar (E), soltar (G), cair ao ser picado, voltar ao ninho, entregar na fazenda. |
| `CicloOvos/Fazenda.luau` | Fazenda pessoal guardada: celeiro, 12 lotes em duas filas, feixe de luz no lote do dono, ovo -> bebé -> adulto, moedas por segundo, tempo menor por nível. |
| `CicloOvos/Descanso.luau` | Áreas de descanso (`ZonaDescanso*`): bancos, candeeiro, flores e cura. |
| `Kit/ProgressionService.luau` | Serviço do kit: XP, níveis, evento `LevelUp`, atributos Level/XP/XPNext e leaderstats. A Fazenda precisa dele. |
| `Kit/HUD.client.luau` | Cópia do cliente do kit: moedas, nível com barra de XP, faixa de "Estado", avisos e botão de ação (G). |
| `Cenario/Mapa.luau` | Cria todas as zonas do jogo dos insetos numa fila (fazenda, spawn, descansos e zonas dos insetos). |
| `Cenario/Montanhas.luau` | Esculpe montanhas realistas (relva, rocha, neve) à volta da Baseplate com Terrain. |
| `Cenario/Muro.luau` | Muro (cópias de um modelo "StudWall" ou tijolo) a seguir o contorno das Parts "Zona...". |
| `Ferramentas/LimpezaScripts.luau` | Apaga scripts de terceiros (backdoors da Toolbox). Correr sempre que se insere um modelo da Toolbox. |

## Como reaproveitar noutro jogo feito a partir do roblox-kit-base

1. Copie a pasta `Insetos/Models` para `games/<jogo>/server/Models`.
2. Copie `Insetos/ZoneEnemy.luau` para `games/<jogo>/server/ZoneEnemy.luau`.
3. Em `games/<jogo>/shared/Config.luau`, cole a secção `Config.Enemies` do
   `Config.exemplo.luau`. Mantenha só os insetos que quiser e troque os nomes das zonas.
4. No Studio, crie uma Part para cada zona, com o nome igual ao campo `Zone` da Config
   (ex.: `ZonaFormiga`), e com **Transparency** = 1, **CanCollide** desligado e
   **Anchored** ligado.
5. Dê **Play**. Os insetos nascem sozinhos dentro das zonas.

Campos principais de cada inseto na Config: `Build` (qual modelo), `Count` (quantos),
`Scale` (tamanho), `Damage`, `ChaseSpeed`/`WanderSpeed`, `FlyHeight` (voadores),
`HopInterval` (saltos), `AttackSound` (ID de áudio).

### O ciclo completo (ovos, fazenda, níveis e descanso)

Precisa do kit (DataService, CurrencyService e Remotes) e de:
1. `Kit/ProgressionService.luau` em `src/server/Services/`, acrescentado à lista `ORDER`
   do `src/server/init.server.luau` depois do CurrencyService.
2. `CicloOvos/*.luau` em `games/<jogo>/server/`, ao lado do ZoneEnemy e da pasta Models.
3. Na Config: `DefaultData.Fazenda = {}` e as secções `Insetos`, `Ovos`, `Fazenda`,
   `Progressao` e `Descanso` do `Config.exemplo.luau`.
4. O HUD do `Kit/HUD.client.luau` (ou pelo menos as partes de "Estado", "Aviso", "Acao"
   e nível) em `src/client/init.client.luau`.
5. As zonas: correr o `Cenario/Mapa.luau` (ou criar as Parts à mão) e depois o
   `Cenario/Muro.luau`.

### Noutro jogo que NÃO usa o kit

O `ZoneEnemy.luau` espera encontrar a Config em `ReplicatedStorage.Game.Config` e a pasta
`Models` ao lado dele (no mesmo sítio dentro do ServerScriptService). Também precisa de
alguém que chame `ZoneEnemy.start()` (no kit, isso é feito automaticamente).

## Como usar o cenário (Montanhas e Muro)

1. Abra o place no Studio, **sem** estar em Play.
2. Abra o ficheiro (ex.: `Cenario/Montanhas.luau`), selecione tudo (Ctrl+A) e copie.
3. Cole na barra **"Execute a command…"** do Studio e carregue em **Enter**.
4. Veja o resultado. **Ctrl+Z** desfaz tudo de uma vez.
5. Guarde com **File → Save to Roblox**.

Os valores de ajuste estão no topo de cada script (`SEMENTE`, `ALTURA_MAX`, `NEVE`,
`MARGEM`, `MODELO`, …).

---

# Resgate Galáctico (pasta `ResgateGalactico/`)

O jogo dos aliens: escavar
criaturas, fugir dos caçadores, laboratório, zoo, loja com Robux e tradução. A versão "oficial"
continua em https://github.com/hallisonmkb/RobloxResgateGalactico.

Está a cópia inteira do jogo, porque muitos módulos dependem uns dos outros (quase todos usam a
`Config`, o `Stats` e o `World`). Para começar um jogo novo, ler primeiro o
[GUIA-NOVO-JOGO.md](GUIA-NOVO-JOGO.md).

| Pasta | O que tem |
| --- | --- |
| `ResgateGalactico/server/` | Módulos do servidor (`games/<jogo>/server`). |
| `ResgateGalactico/server/Models/` | Modelos feitos por código: ETs (Grey, Mantis, Reptiliano, Nórdico, Tall White, Orelhudo, Yeti, Pé Grande, Dama Geada), estação espacial e árvores. |
| `ResgateGalactico/client/` | Módulos do cliente (`games/<jogo>/client`). |
| `ResgateGalactico/shared/` | `Config.exemplo.luau` (todos os números do jogo; os Ids dos produtos estão a 0), `Traducoes.luau`, `AnimalRig.luau`. |
| `ResgateGalactico/kit/` | O kit base como está neste jogo (`src/` e `default.project.json`). |
| `ResgateGalactico/icones/` | Scripts PowerShell que geram ícones e capas com o Chrome/Edge. |

## Peças que se levam sozinhas (pouca ou nenhuma dependência)

| Ficheiro | Para que serve | Do que precisa |
| --- | --- | --- |
| `client/Idioma.luau` + `shared/Traducoes.luau` | Mostra o jogo em inglês/espanhol conforme o idioma da conta. Vigia todos os textos do ecrã e troca-os pela tabela; o resto do jogo continua escrito em português. | Só da tabela. Chamar `Idioma.start()` no início do cliente. |
| `client/Foto.luau` | Modo foto (tecla P): esconde painéis, letreiros e nomes para tirar capturas limpas. | Nada. |
| `icones/gerar.ps1` | Ícones 512×512 de produtos e passes, a partir de uma lista (emoji, título, cores). | Chrome ou Edge instalado. |
| `icones/gerar-fotos.ps1` | Ícone e capas do jogo a partir de capturas (recorta e põe o título). | Capturas em `fontes/` tiradas com o modo foto. |
| `server/Models/*.luau` | Modelos de ETs montados por código, com esqueleto para animar. | `Models/Parts.luau` e `Models/Biped.luau`; a animação está no `server/Rig.luau`. |
| `client/Jato.luau` | Mochila a jato: subir, planar, combustível, altura máxima. | `Config.Jato` e os atributos do jogador escritos pelo `Stats`. |
| `server/Daily.luau` + `client/DailyUI.luau` | Recompensa diária de 7 dias. | `Config.Daily`, `Stats`, `Remotes`. |

## Sistemas que vêm em conjunto

| Sistema | Ficheiros | Notas |
| --- | --- | --- |
| Caçadores nos caminhos | `server/Hunters.luau`, `server/Aliens.luau`, `server/Rig.luau`, `client/VisionCone.luau` | 9 comportamentos (emboscada, teletransporte, investida, cerco em matilha…), visão em cone, ouvido, patrulha, e temperamento por indivíduo (Direto, Antecipa, Corta, Flanqueia, Arisco). Números em `Config.Hunters`. |
| Chefes de planeta | `server/Boss.luau` | Vagueia, ruge, persegue, voa e sopra fogo ou gelo. Números em `Config.Bosses`. |
| Animais importados | `server/Animals.luau`, `server/Creatures.luau`, `shared/AnimalRig.luau`, `client/CreatureAnim.luau` | Anima modelos da pasta `ServerStorage.Animals` (por juntas ou por ossos). |
| Cavar | `server/Dig.luau`, `client/Mounds.luau` | Covas em bloco, uma criatura por cova, tamanho conforme o animal. |
| Loja e Robux | `server/Shop.luau`, `client/ShopUI.luau`, `server/Upgrades.luau`, `client/UpgradeBoards.luau`, `server/Rebirth.luau`, `client/Catalog.luau` | Produtos e passes em `Config.Monetization` (Id = 0 esconde a compra). |
| Mundo | `server/World.luau`, `server/Travel.luau`, `server/Events.luau`, `server/Cold.luau`, `client/Weather.luau` | Mapa todo feito por código: estação, planetas, caminhos com fendas e barreiras. |
| Zoo e laboratório | `server/Zoo.luau`, `server/Lab.luau`, `server/Carry.luau`, `client/FeedFx.luau` | Renda por segundo, renda offline, alimentar, vender, prémios de coleção. |
