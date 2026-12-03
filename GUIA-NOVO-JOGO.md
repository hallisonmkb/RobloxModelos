# Guia para um jogo novo

O que se aprendeu a fazer o Resgate Galáctico (novembro de 2026), para o próximo jogo começar
com tudo isto já resolvido. Os preços, taxas e ecrãs do Roblox são os dessa altura e podem ter
mudado: confirmar no painel antes de decidir.

Como criar a pasta, o git e o Rojo está no `C:\Roblox\CLAUDE.md` (secção "Projeto novo"). Este
guia trata do resto: o que reaproveitar, o que o Roblox exige e o que correu mal.

## 1. O que levar logo no primeiro dia

Copiar de `Modelos/ResgateGalactico/` para o jogo novo (ver o README para a lista completa):

| O quê | Porquê levar desde o início |
| --- | --- |
| `client/Idioma.luau` + `shared/Traducoes.luau` | Tradução para inglês e espanhol. Esvaziar a tabela e ir acrescentando uma linha por cada texto novo: é muito mais barato do que traduzir 230 textos no fim. |
| `client/Foto.luau` | Modo foto (tecla P). Sem ele não se conseguem capas limpas. |
| `icones/*.ps1` | Ícones de produtos e capas do jogo sem precisar de programa de desenho. |
| `Ferramentas/LimpezaScripts.luau` | Correr depois de inserir qualquer coisa da Toolbox. |

Regras de escrita que poupam trabalho depois:

- **Todos os textos em português, num só sítio quando possível** (`Config`), e avisos ao jogador
  sempre pela mesma função (`Stats.notify`). O `Idioma` traduz o que aparece no ecrã, seja qual
  for o código que o escreveu.
- **Texto com partes que mudam** (números, nomes): na tabela usa-se `{1}`, `{2}`; `{1:t}` traduz
  também essa parte; `{1:d}` é para nomes de criatura com raridade.
- **Números de balanceamento só na `Config`**, nunca espalhados pelo código.
- **Servidor decide tudo o que vale dinheiro** (moedas, raridades, compras); o cliente só mostra.

## 2. Dinheiro a sério (Robux)

- **Produtos (compra repetida) e passes (compra única)** criam-se no Creator Dashboard, em
  **Monetization**. O número de cada um vai para `Config.Monetization`. Com `Id = 0` a compra
  fica escondida na loja, por isso o jogo pode ser publicado antes de os criar.
- **Managed pricing**: ligado. O Roblox ajusta os preços por país. Ao ligar aparecem dois
  avisos a aceitar ("One-Time Acknowledgement" e "Protect your revenue").
- **O que foi posto à venda** (ainda sem dados de vendas para saber o que resulta): pacote de iniciante de compra
  única, moeda do jogo medida em minutos de renda (não um valor fixo, para não desvalorizar),
  subir de nível, reviver sem perder a carga, e passes de conforto (renda a dobrar, tanque
  infinito, VIP).
- **Botões rápidos** no ecrã para as três ou quatro compras principais, e a secção de Robux no
  topo da loja.
- **Nunca vender sorte.** Qualquer compra que dê itens ao acaso ou melhore a hipótese de sair
  um item raro conta para o Roblox como "item aleatório pago": obriga a mostrar probabilidades
  e bloqueia o jogo em alguns países. No Resgate Galáctico a sorte a cavar dependia do nível, e
  o nível comprava-se com Robux; teve de ser desligada (`Config.Nivel.LuckPerLevel = 0`).
- **Testar compras**: dentro do Studio não gastam Robux; no jogo publicado gastam.

## 3. Publicar e chegar aos jogadores

Tudo em **Creator Dashboard > (jogo) > Manage audience**. Passos, pela ordem em que apareceram:

| Passo | Notas |
| --- | --- |
| Verificar identidade (documento) | Feito pelo dono da conta. |
| Verificação em dois passos | Ao ligar, o Studio perde o login: aparece "Failed to fetch place info". Resolve-se com File > Log Out e novo login. Guardar os códigos de recuperação num gestor de palavras-passe. |
| Detalhes do jogo | Nome, descrição, género (só se pode mudar de 30 em 30 dias). |
| Questionário de conteúdo | Ver secção 4. |
| Taxa "Kids & Select" | 1.000 Robux (11,99 € no site), devolvida ao fim de cerca de 90 dias. |
| 100 jogadores muito ativos | É um passo SEPARADO da taxa. Ou se espera, ou paga-se 50.000 Robux (cerca de 500 €) para saltar. "Muito ativos" são contas que jogam muito Roblox e costumam comprar. |

Até os dois últimos passos estarem feitos, o jogo é público mas **só para 16+**: os menores não
o veem em lado nenhum.

**Descrição do jogo**: o filtro do Roblox rejeita com facilidade. Escrever sem emojis, sem a
palavra "Robux", sem "grátis", sem "matar/morrer" e sem números soltos. As duas primeiras linhas
são as que aparecem sem clicar, por isso levam as palavras que as crianças pesquisam (zoo,
animais, dinossauro…). A pesquisa lê nome e descrição, mas o nome pesa mais: juntar palavras
simples ao nome ("Nome do Jogo: Zoo de Animais") ajuda.

**Divulgação paga** (menu Ads): é leilão com orçamento diário, não um preço fixo. Só faz
sentido depois de o jogo abrir aos menores e de se saber, com amigos a testar, que as pessoas
ficam mais do que os primeiros minutos.

## 4. Questionário de conteúdo: como responder

O próprio formulário tem um botão de guia (ícone de livro) com as regras do Roblox. As que
contaram:

- **Violência "contra humanos"**: os avatares do Roblox contam como humanos. Se criaturas
  atacam o jogador, é "sim", mesmo que o jogador nunca ataque ninguém.
- **Câmara normal do Roblox**: marcar "frequente de longe" **e** "rara de perto". "Frequente de
  perto" é só para jogos em primeira pessoa.
- **Estilo**: blocos coloridos = "infantil". Cenário inventado = "fantástico".
- **Sangue**: faíscas e clarões não contam; partículas vermelhas ao acertar contam.
- **Compras digitais**: sim. Itens ao acaso: só "não" se a secção 2 for cumprida.
- **Chat**: a pergunta diz "sim" se os jogadores comunicam entre si. Com o chat do Roblox
  ligado, "sim" é a resposta segura (no Resgate Galáctico o dono escolheu "não").
- As sete perguntas do Roblox (ponto de encontro social, desenho livre, temas sensíveis,
  conteúdo de outros jogos, IA, partilha de media, vídeo automático): "não" num jogo normal.

Resultado com estas respostas: Roblox "Mild", Brasil 14 anos, PEGI 7, ESRB Everyone 10+.

## 5. Tradução

Duas camadas, as duas ligadas:

1. **No painel (Localization)**: idioma original = **Portuguese** (vem "English" por defeito e
   assim não funciona); adicionar inglês e espanhol; ligar a tradução automática de "Strings &
   Products" e "Experience Information" em cada um; em Settings ligar "Automatic Text Capture"
   e "Enable translated text". Traduz nome, descrição, produtos e passes. Demora dias.
2. **No jogo (`Idioma` + `Traducoes`)**: tradução imediata e controlada dos textos do ecrã.
   Idioma da conta em português fica como está, espanhol vê espanhol, os outros veem inglês.
   Testar na Command Bar (vista Client, jogo a correr):
   `game.Players.LocalPlayer:SetAttribute("IdiomaTeste", "en")`.

Cuidados: nomes postos em maiúsculas por código precisam de linha própria na tabela (a função
de maiúsculas do Luau não mexe em letras com acento); a lista de jogadores e o chat são do
Roblox e só mudam com a camada 1.

## 6. Ícone e capas

- **Tamanhos**: ícone 512×512; capa 1920×1080.
- **Duas listas de capas separadas** em Places > (place) > Thumbnails: **Experience Detail
  Page** (página do jogo) e **Home Page** (listas da página inicial, com caixa "Active"). É
  preciso enviar para as duas.
- **Capturas**: carregar em P (modo foto), Win+Shift+S, colar no Paint e guardar em
  `assets/icones/fontes/` (pasta fora do git: as capturas mostram o ambiente de trabalho).
  Depois correr `gerar-fotos.ps1`. Uma captura com letreiros por cima não se salva: tentar
  disfarçá-los com manchas ficou mau.
- Os ícones feitos com emojis do Windows funcionam, mas os emojis são da Microsoft; as capas
  feitas com capturas do próprio jogo não têm essa dúvida.

## 7. Erros que custaram tempo

- **Letreiro ao lado em vez de por cima**: `StudsOffsetWorldSpace` segue a rotação da peça. Um
  cilindro deitado empurra o letreiro para o lado; prender o letreiro a uma peça direita.
- **Objetos ao acaso ficam aos montes**: para espalhar por igual, dividir o espaço livre em
  partes iguais e pôr um por parte, tirando primeiro as zonas dos obstáculos.
- **Modelos importados que não animam**: ver se o modelo tem juntas (Motor6D) ou ossos (Bone);
  os de ossos precisam de `Rig = "Bones"` na Config.
- **Modelo a andar de costas**: `Yaw = 180` na espécie.
- **Painéis por cima uns dos outros ao longe**: tamanho do BillboardGui em studs
  (`UDim2.fromScale`), não em píxeis.
- **Títulos da loja todos no fim**: faltava `LayoutOrder` nas linhas.
- **Sons**: procurar na biblioteca de áudio do Roblox (ProSoundEffects) e pôr o Id em
  `Config.Sounds`; limitar a repetição com um intervalo mínimo por tipo de som.
- **Mapa feito pelo servidor**: mudanças no mapa só aparecem depois de parar e voltar a dar
  Play.
- **Mexer nas juntas do boneco do jogador não faz nada** (Céu Neon, 03/12/2026): os bonecos R15
  novos vêm com 0 `Motor6D`; as juntas são `AnimationConstraint`, ligadas por `Attachment0` e
  `Attachment1`. Código que procura `Motor6D` (ombros, pescoço) não encontra nada e falha em silêncio.
  Procurar os dois tipos e, antes de tentar outra solução, escrever no Output quantas juntas de cada
  tipo o boneco tem.
- **Tudo repetido no Workspace e o jogo a travar, só no Studio** (Céu Neon, 02/12/2026): teclas do
  jogo com Ctrl disparam atalhos do Studio durante o Play. Ctrl+A seleciona tudo e Ctrl+D duplica
  (a cidade inteira, só no cliente). Sinais: cópias só no cliente, a subir uma de cada vez, pastas a
  azul no Explorer e contornos azuis no mundo. Não usar Ctrl como tecla do jogo no Studio (dar outra
  tecla quando `RunService:IsStudio()`), e pôr `Archivable = false` nas pastas que o servidor cria.
  Antes de culpar o streaming ou o código, perguntar que teclas estavam premidas quando aconteceu.

## 8. Como trabalhar com o dono do projeto

- Não é programador: passos no Studio e no PowerShell com menus, botões e comandos exatos.
- Pede uma coisa de cada vez e testa no Play; dizer sempre o que não foi testado.
- **File > Publish** é sempre dele; lembrar quando há alterações só locais.
- Enviar para o GitHub só quando ele pede.
- No painel do Roblox, pedir confirmação antes de aceitar termos, definir preços ou submeter
  formulários; compras de Robux e pagamentos são sempre feitos por ele.
- Não guardar códigos de recuperação nem palavras-passe na memória nem em ficheiros.
