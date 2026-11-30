--!strict
-- Traducoes: textos do jogo em inglês e espanhol. O jogo está escrito em português; o cliente
-- (client/Idioma) troca cada texto que aparece no ecrã pelo do idioma do jogador.
--
-- Cada linha é { português, inglês, espanhol }. O espanhol pode faltar (fica igual ao português).
-- {1}, {2}… marcam as partes que mudam (números, nomes). Com ":t" a parte também é traduzida por
-- esta tabela ({1:t}: nome de planeta, raridade, melhoria…); com ":d" é o nome de uma criatura
-- ("Lizard Comum (Dourada)": traduz a raridade e a variante).
--
-- Texto novo no jogo: acrescentar aqui uma linha com o texto EXATAMENTE como aparece. O que não
-- estiver aqui fica em português (e o Roblox ainda pode traduzi-lo sozinho, mais tarde).

local T: { { string } } = {
	-- Termos (usados dentro de outras frases com :t) ------------------------------------------
	{ "Créditos", "Credits" },
	{ "Lua Poeira", "Dust Moon", "Luna Polvo" },
	{ "Savana Dracena", "Dracaena Savanna", "Sabana Dracena" },
	{ "Rota da Lua Poeira", "Dust Moon Route", "Ruta de la Luna Polvo" },
	{ "Trilho da Savana", "Savanna Trail", "Sendero de la Sabana" },
	{ "Caminho Arco-íris", "Rainbow Path", "Camino Arcoíris" },
	{ "Comum", "Common", "Común" },
	{ "Incomum", "Uncommon", "Poco común" },
	{ "Raro", "Rare" },
	{ "Épico", "Epic" },
	{ "Lendário", "Legendary", "Legendario" },
	{ "Mítico", "Mythic" },
	{ "Dourada", "Golden", "Dorada" },
	{ "Arco-íris", "Rainbow", "Arcoíris" },
	{ "Galáctica", "Galactic" },
	{ "Prateada", "Silver", "Plateada" },
	{ "Calmo", "Calm", "Tranquilo" },
	{ "Atenção", "Caution", "Atención" },
	{ "Perigo", "Danger", "Peligro" },
	{ "Extremo", "Extreme" },
	{ "Mochila-Jato", "Jetpack", "Mochila propulsora" },
	{ "Broca", "Drill", "Taladro" },
	{ "Laboratório", "Lab", "Laboratorio" },
	{ "Espaço do Zoo", "Zoo Space", "Espacio del Zoo" },
	{ "Tanque de Combustível", "Fuel Tank", "Tanque de combustible" },
	{ "Comida Intergaláctica", "Intergalactic Food", "Comida intergaláctica" },
	{ "Dragão Negro", "Black Dragon", "Dragón Negro" },
	{ "Hidra", "Hydra" },
	{ "O Dragão Negro", "The Black Dragon", "El Dragón Negro" },
	{ "O T-Rex", "The T-Rex", "El T-Rex" },
	{ "A Hidra", "The Hydra", "La Hidra" },
	{ "A Triple Cobra", "The Triple Cobra", "La Triple Cobra" },
	{ "As hienas", "The hyenas", "Las hienas" },
	{ "O crocodilo", "The crocodile", "El cocodrilo" },
	{ "Os lobos", "The wolves", "Los lobos" },
	{ "O urso-polar", "The polar bear", "El oso polar" },
	{ "O Dark Unicorn", "The Dark Unicorn", "El Dark Unicorn" },
	{ "O gorila", "The gorilla", "El gorila" },
	{ "Os velociraptores", "The velociraptors", "Los velocirraptores" },

	-- Painel do jogador ------------------------------------------------------------------------
	{ "Créditos: {1}", "Credits: {1}" },
	{ "Nos braços: {1:d}", "Carrying: {1:d}", "En brazos: {1:d}" },
	{ "Carga: {1}", "Cargo: {1}" },
	{ "Laboratório: vazio", "Lab: empty", "Laboratorio: vacío" },
	{ "Laboratório: {1} ({2} s)", "Lab: {1} ({2} s)", "Laboratorio: {1} ({2} s)" },
	{
		"Laboratório: {1} ({2} s) · {3} pronta",
		"Lab: {1} ({2} s) · {3} ready",
		"Laboratorio: {1} ({2} s) · {3} lista",
	},
	{
		"Laboratório: {1} ({2} s) · {3} prontas",
		"Lab: {1} ({2} s) · {3} ready",
		"Laboratorio: {1} ({2} s) · {3} listas",
	},
	{ "Laboratório: · {1} pronta", "Lab: {1} ready", "Laboratorio: {1} lista" },
	{ "Laboratório: · {1} prontas", "Lab: {1} ready", "Laboratorio: {1} listas" },
	{ "🐾 Animais {1:t}: {2}", "🐾 Animals {1:t}: {2}", "🐾 Animales {1:t}: {2}" },
	{ "🐾 Animais: {1}", "🐾 Animals: {1}", "🐾 Animales: {1}" },
	{ "Renda: +{1} CR/s", "Income: +{1} CR/s", "Ingresos: +{1} CR/s" },
	{
		"⭐ Nível {1} · {2} XP · 🐾 {3:t}",
		"⭐ Level {1} · {2} XP · 🐾 {3:t}",
		"⭐ Nivel {1} · {2} XP · 🐾 {3:t}",
	},
	{ "⭐ Nível {1} · {2} XP", "⭐ Level {1} · {2} XP", "⭐ Nivel {1} · {2} XP" },
	{
		"⭐ Nível {1} · máximo · 🐾 {2:t}",
		"⭐ Level {1} · max · 🐾 {2:t}",
		"⭐ Nivel {1} · máximo · 🐾 {2:t}",
	},
	{ "⭐ Nível {1} · máximo", "⭐ Level {1} · max", "⭐ Nivel {1} · máximo" },
	{ "⭐ Nível {1}", "⭐ Level {1}", "⭐ Nivel {1}" },
	{
		"💖 Reviver com a carga ({1} s)",
		"💖 Revive with cargo ({1} s)",
		"💖 Revivir con la carga ({1} s)",
	},

	-- Guia (faixa no topo e seta) --------------------------------------------------------------
	{
		"🦒 Leve a criatura ao SEU ZOO e carregue E para a soltar",
		"🦒 Take the creature to YOUR ZOO and press E to release it",
		"🦒 Lleva la criatura a TU ZOO y pulsa E para soltarla",
	},
	{
		"✨ Criatura pronta! Vá ao TANQUE do laboratório e carregue E para pegar",
		"✨ Creature ready! Go to the lab TANK and press E to pick it up",
		"✨ ¡Criatura lista! Ve al TANQUE del laboratorio y pulsa E para recogerla",
	},
	{
		"🧪 Leve a carga ({1}) ao LABORATÓRIO e carregue E para descontaminar",
		"🧪 Take your cargo ({1}) to the LAB and press E to decontaminate",
		"🧪 Lleva la carga ({1}) al LABORATORIO y pulsa E para descontaminar",
	},
	{
		"⏳ A descontaminar… faltam {1} s (pode ir cavar mais)",
		"⏳ Decontaminating… {1} s left (you can go dig more)",
		"⏳ Descontaminando… faltan {1} s (puedes ir a cavar más)",
	},
	{
		"⛏️ Vá a um planeta (portal ou caminho) e cave para encontrar criaturas",
		"⛏️ Go to a planet (portal or path) and dig to find creatures",
		"⛏️ Ve a un planeta (portal o camino) y cava para encontrar criaturas",
	},
	{ "⬇ {1:t}", "⬇ {1:t}", "⬇ {1:t}" },
	{ "Seu zoo", "Your zoo", "Tu zoo" },
	{ "A descontaminar", "Decontaminating", "Descontaminando" },

	-- Botões de ação (tecla E) -----------------------------------------------------------------
	{ "Cavar", "Dig" },
	{ "Descontaminar", "Decontaminate" },
	{ "Descontaminar ({1})", "Decontaminate ({1})" },
	{ "Pegar criatura", "Pick up creature", "Recoger criatura" },
	{ "Pegar criatura ({1} pronta)", "Pick up creature ({1} ready)", "Recoger criatura ({1} lista)" },
	{ "Pegar criatura ({1} prontas)", "Pick up creature ({1} ready)", "Recoger criatura ({1} listas)" },
	{ "Vender", "Sell" },
	{ "Vender ({1} CR)", "Sell ({1} CR)" },
	{ "Alimentar", "Feed" },
	{ "Alimentar ({1} CR)", "Feed ({1} CR)" },
	{
		"Alimentar (🍖 refeição · tem {1})",
		"Feed (🍖 meal · you have {1})",
		"Alimentar (🍖 comida · tienes {1})",
	},
	{ "Acariciar", "Pet" },
	{ "Deixe-o feliz", "Make it happy", "Hazlo feliz" },
	{ "Melhorar", "Upgrade", "Mejorar" },
	{ "Melhorar ({1} CR)", "Upgrade ({1} CR)", "Mejorar ({1} CR)" },
	{ "{1:t} nível {2} → {3}", "{1:t} level {2} → {3}", "{1:t} nivel {2} → {3}" },
	{ "Nível máximo", "Max level", "Nivel máximo" },
	{ "Soltar no zoo", "Release in zoo", "Soltar en el zoo" },
	{ "Entrada do zoo", "Zoo entrance", "Entrada del zoo" },
	{ "Soltar aqui", "Release here", "Soltar aquí" },
	{ "Voltar à estação", "Back to station", "Volver a la estación" },
	{ "Teleporte (só sem carga)", "Teleport (no cargo only)", "Teletransporte (solo sin carga)" },
	{ "Portal para {1:t}", "Portal to {1:t}", "Portal a {1:t}" },

	-- Letreiros do mundo -----------------------------------------------------------------------
	{ "LABORATÓRIO", "LAB", "LABORATORIO" },
	{ "ZOOLÓGICO GALÁCTICO", "GALACTIC ZOO" },
	{ "SALTE!", "JUMP!", "¡SALTA!" },
	{ "Terreno disponível", "Plot available", "Terreno disponible" },
	-- Nomes das rotas em maiúsculas, como saem no letreiro de aviso (o "í" fica minúsculo: a
	-- função de maiúsculas do Luau não mexe em letras com acento).
	{ "ROTA DA LUA POEIRA", "DUST MOON ROUTE", "RUTA DE LA LUNA POLVO" },
	{ "TRILHO DA SAVANA", "SAVANNA TRAIL", "SENDERO DE LA SABANA" },
	{ "CAMINHO ARCO-íRIS", "RAINBOW PATH", "CAMINO ARCOÍRIS" },
	{ "{1:t}: cuidado com a carga!", "{1:t}: watch your cargo!", "{1:t}: ¡cuidado con la carga!" },
	{ "👑 Chefe: {1:t}", "👑 Boss: {1:t}", "👑 Jefe: {1:t}" },
	{ "🔒 {1:t}", "🔒 {1:t}", "🔒 {1:t}" },
	{
		"Mochila-Jato nível {1} (terminal na estação)",
		"Jetpack level {1} (terminal at the station)",
		"Mochila propulsora nivel {1} (terminal en la estación)",
	},
	{ "🔒 Nível {1}", "🔒 Level {1}", "🔒 Nivel {1}" },
	{ "⭐ MÁX ⭐", "⭐ MAX ⭐" },
	{ "{1} Mochila-Jato", "{1} Jetpack", "{1} Mochila propulsora" },
	{ "{1} Broca", "{1} Drill", "{1} Taladro" },
	{ "{1} Laboratório", "{1} Lab", "{1} Laboratorio" },
	{ "{1} Espaço do Zoo", "{1} Zoo Space", "{1} Espacio del Zoo" },
	{ "{1} Tanque de Combustível", "{1} Fuel Tank", "{1} Tanque de combustible" },
	{ "😊 Feliz!", "😊 Happy!", "😊 ¡Feliz!" },

	-- Loja ---------------------------------------------------------------------------------------
	{ "Catálogo", "Catalog" },
	{ "Loja", "Shop", "Tienda" },
	{ "Nível", "Level", "Nivel" },
	{ "Em breve", "Coming soon", "Próximamente" },
	{ "Nível máximo!", "Max level!", "¡Nivel máximo!" },
	{
		"Faltam {1} XP · subir abre melhorias novas",
		"{1} XP to go · leveling up unlocks new upgrades",
		"Faltan {1} XP · subir desbloquea mejoras nuevas",
	},
	{ "Máximo", "Max" },
	{ "Subir · R$ {1}", "Level up · R$ {1}" },
	{ "Renascer", "Rebirth", "Renacer" },
	{ "♻️ Renascer ({1} feito)", "♻️ Rebirth ({1} done)", "♻️ Renacer ({1} hecho)" },
	{ "♻️ Renascer ({1} feitos)", "♻️ Rebirth ({1} done)", "♻️ Renacer ({1} hechos)" },
	{
		"Melhorias voltam ao nível 1 · renda +{1}% para sempre",
		"Upgrades reset to level 1 · income +{1}% forever",
		"Las mejoras vuelven al nivel 1 · ingresos +{1}% para siempre",
	},
	{
		"Precisa de todas as melhorias no máximo · dá renda +{1}%",
		"Needs all upgrades maxed · gives income +{1}%",
		"Necesita todas las mejoras al máximo · da ingresos +{1}%",
	},
	{ "Confirmar?", "Confirm?", "¿Confirmar?" },
	{ "Com Créditos", "With Credits", "Con Créditos" },
	{ "Fatos de astronauta", "Astronaut suits", "Trajes de astronauta" },
	{ "Tirar", "Take off", "Quitar" },
	{ "Vestir", "Wear", "Poner" },
	{ "Cor do Fato Básico", "Basic Suit color", "Color del Traje Básico" },
	{
		"Troca a cor do fato inicial (grátis)",
		"Change the starter suit color (free)",
		"Cambia el color del traje inicial (gratis)",
	},
	{ "Mudar cor", "Change color", "Cambiar color" },
	{ "Com Robux", "With Robux", "Con Robux" },
	{ "Ativo", "Active", "Activo" },
	{ "Fato Básico", "Basic Suit", "Traje Básico" },
	{
		"O fato simples com que todos começam",
		"The simple suit everyone starts with",
		"El traje sencillo con el que todos empiezan",
	},
	{ "Roupa Polar", "Polar Suit", "Traje Polar" },
	{
		"Casaco térmico: protege do frio do Glacius",
		"Thermal coat: protects from the cold of Glacius",
		"Abrigo térmico: protege del frío de Glacius",
	},
	{ "Fato Prateado", "Silver Suit", "Traje Plateado" },
	{
		"Prateado brilhante com capacete de vidro",
		"Shiny silver with a glass helmet",
		"Plateado brillante con casco de cristal",
	},
	{ "Fato Laranja", "Orange Suit", "Traje Naranja" },
	{
		"Laranja de missão, com arnês preto",
		"Mission orange, with a black harness",
		"Naranja de misión, con arnés negro",
	},
	{ "Fato Branco", "White Suit", "Traje Blanco" },
	{
		"Branco com riscas vermelhas e arnês",
		"White with red stripes and a harness",
		"Blanco con rayas rojas y arnés",
	},
	{ "Saco de Créditos", "Bag of Credits", "Saco de Créditos" },
	{
		"30 minutos da renda do zoo (mínimo 2.500)",
		"30 minutes of zoo income (minimum 2,500)",
		"30 minutos de ingresos del zoo (mínimo 2.500)",
	},
	{ "Cofre de Créditos", "Vault of Credits", "Cofre de Créditos" },
	{
		"4 horas da renda do zoo (mínimo 15.000)",
		"4 hours of zoo income (minimum 15,000)",
		"4 horas de ingresos del zoo (mínimo 15.000)",
	},
	{ "Banquete Galáctico", "Galactic Feast" },
	{
		"10 refeições para as criaturas do zoo crescerem",
		"10 meals to make your zoo creatures grow",
		"10 comidas para que crezcan las criaturas del zoo",
	},
	{ "Iniciante", "Starter", "Inicial" },
	{ "Pacote de Iniciante", "Starter Pack", "Paquete Inicial" },
	{
		"5.000 Créditos + 10 refeições + 60 XP (uma vez)",
		"5,000 Credits + 10 meals + 60 XP (one time)",
		"5.000 Créditos + 10 comidas + 60 XP (una vez)",
	},
	{ "Reviver com a carga", "Revive with cargo", "Revivir con la carga" },
	{
		"Volta ao planeta com a carga que levava",
		"Go back to the planet with the cargo you had",
		"Vuelve al planeta con la carga que llevabas",
	},
	{ "Nível +1", "Level +1", "Nivel +1" },
	{ "Subir de nível", "Level up", "Subir de nivel" },
	{ "Sobe já para o nível seguinte", "Jump straight to the next level", "Sube ya al siguiente nivel" },
	{ "Laboratório instantâneo", "Instant lab", "Laboratorio instantáneo" },
	{
		"Acaba já a descontaminação",
		"Finish decontamination right now",
		"Termina ya la descontaminación",
	},
	{
		"Zoo rende +25% e coroa dourada no nome do zoo",
		"Zoo earns +25% and a golden crown on your zoo name",
		"El zoo rinde +25% y corona dorada en el nombre del zoo",
	},
	{ "Tanque ∞", "Tank ∞" },
	{ "Tanque infinito", "Infinite tank" },
	{
		"A Mochila-Jato nunca fica sem combustível",
		"The Jetpack never runs out of fuel",
		"La mochila propulsora nunca se queda sin combustible",
	},
	{ "Broca turbo", "Turbo drill", "Taladro turbo" },
	{
		"Cava duas vezes mais depressa para sempre",
		"Dig twice as fast forever",
		"Cava el doble de rápido para siempre",
	},
	{ "Renda ×2", "Income ×2", "Ingresos ×2" },
	{
		"O zoo rende o dobro para sempre",
		"Your zoo earns double forever",
		"El zoo rinde el doble para siempre",
	},
	{ "Mochila extra", "Extra backpack" },
	{
		"+1 criatura na carga para sempre",
		"+1 creature in your cargo forever",
		"+1 criatura en la carga para siempre",
	},

	-- Catálogo -----------------------------------------------------------------------------------
	{ "⭐ Só em eventos", "⭐ Events only", "⭐ Solo en eventos" },
	{ "{1:t} · {2:t}", "{1:t} · {2:t}", "{1:t} · {2:t}" },
	{
		"📖 Catálogo de Animais · {1} descobertos",
		"📖 Animal Catalog · {1} discovered",
		"📖 Catálogo de Animales · {1} descubiertos",
	},
	{ "⭐ Lendários {1}", "⭐ Legendaries {1}", "⭐ Legendarios {1}" },
	{ "Lua Poeira {1}", "Dust Moon {1}", "Luna Polvo {1}" },
	{ "🏆 Lua Poeira {1}", "🏆 Dust Moon {1}", "🏆 Luna Polvo {1}" },
	{ "Savana Dracena {1}", "Dracaena Savanna {1}", "Sabana Dracena {1}" },
	{ "🏆 Savana Dracena {1}", "🏆 Dracaena Savanna {1}", "🏆 Sabana Dracena {1}" },
	{ "Comprar {1:t}", "Buy {1:t}", "Comprar {1:t}" },
	{ "R$ {1} · {2:t}", "R$ {1} · {2:t}", "R$ {1} · {2:t}" },
	{
		"Descubra todos os animais de um planeta: renda +{1}% para sempre e um prémio em Créditos.",
		"Discover every animal on a planet: income +{1}% forever and a Credits prize.",
		"Descubre todos los animales de un planeta: ingresos +{1}% para siempre y un premio en Créditos.",
	},

	-- Recompensa diária --------------------------------------------------------------------------
	{ "🎁 Recompensa diária", "🎁 Daily reward", "🎁 Recompensa diaria" },
	{
		"Entre todos os dias: o prémio cresce. Se falhar um dia, volta ao dia 1.",
		"Come back every day: the prize grows. Miss a day and it returns to day 1.",
		"Entra todos los días: el premio crece. Si fallas un día, vuelve al día 1.",
	},
	{ "Dia {1}", "Day {1}", "Día {1}" },
	{ "Receber", "Claim", "Recibir" },
	{
		"🎁 Dia {1}: {2}! Volte amanhã para o dia {3}.",
		"🎁 Day {1}: {2}! Come back tomorrow for day {3}.",
		"🎁 Día {1}: {2}! Vuelve mañana para el día {3}.",
	},

	-- Avisos: caçadores e chefes -----------------------------------------------------------------
	{
		"{1:t} atirou você para fora da rota e a carga voltou para o planeta!",
		"{1:t} knocked you off the route and your cargo went back to the planet!",
		"¡{1:t} te lanzó fuera de la ruta y la carga volvió al planeta!",
	},
	{
		"{1:t} devorou você! A carga voltou para o planeta.",
		"{1:t} devoured you! Your cargo went back to the planet.",
		"¡{1:t} te devoró! La carga volvió al planeta.",
	},
	{
		"💖 Reviveu com a carga! Fuja: tem 8 segundos de proteção.",
		"💖 Revived with your cargo! Run: you have 8 seconds of protection.",
		"💖 ¡Reviviste con la carga! Huye: tienes 8 segundos de protección.",
	},
	{
		"Paralisado pela luz do disco! Fuja da luz quando passar.",
		"Frozen by the saucer's light! Run from the light when it passes.",
		"¡Paralizado por la luz del platillo! Huye de la luz cuando pase.",
	},
	{ "Você despistou {1:t} a voar!", "You shook off {1:t} by flying!", "¡Despistaste a {1:t} volando!" },
	{
		"❄️ O gelo está a atingir você! Saia do sopro!",
		"❄️ The ice is hitting you! Get out of the breath!",
		"❄️ ¡El hielo te está alcanzando! ¡Sal del aliento!",
	},
	{
		"❄️ O sopro de gelo de {1:t} acabou com você!",
		"❄️ The ice breath of {1:t} finished you!",
		"❄️ ¡El aliento de hielo de {1:t} acabó contigo!",
	},
	{
		"❄️ {1:t} vai soprar gelo! Saia da frente!",
		"❄️ {1:t} is about to breathe ice! Get out of the way!",
		"❄️ ¡{1:t} va a soplar hielo! ¡Apártate!",
	},
	{
		"👑 {1:t} viu você! Fuja para longe!",
		"👑 {1:t} spotted you! Run far away!",
		"👑 ¡{1:t} te vio! ¡Huye lejos!",
	},
	{
		"Está dentro da aura do Nórdico: aqui os ETs não pegam a carga.",
		"You are inside the Nordic's aura: aliens can't take your cargo here.",
		"Estás dentro del aura del Nórdico: aquí los ETs no te quitan la carga.",
	},
	{
		'O Nórdico fala na sua mente: "{1:t}"',
		'The Nordic speaks in your mind: "{1:t}"',
		'El Nórdico habla en tu mente: "{1:t}"',
	},
	{ 'A Professora diz: "{1:t}"', 'The Teacher says: "{1:t}"', 'La Profesora dice: "{1:t}"' },
	{
		"Quanto mais rara a criatura que leva, mais depressa os ETs correm.",
		"The rarer the creature you carry, the faster the aliens run.",
		"Cuanto más rara la criatura que llevas, más rápido corren los ETs.",
	},
	{
		"A Mantis esconde-se camuflada na beira da rota. Passe pelo meio!",
		"The Mantis hides camouflaged at the edge of the route. Go through the middle!",
		"La Mantis se esconde camuflada al borde de la ruta. ¡Pasa por el medio!",
	},
	{
		"Quando a Mantis se ergue e abre os braços, desvie para o lado.",
		"When the Mantis rears up and opens its arms, dodge to the side.",
		"Cuando la Mantis se levanta y abre los brazos, esquiva hacia un lado.",
	},
	{
		"O Grey reaparece à sua frente, mas demora um instante a poder agarrar.",
		"The Grey reappears in front of you, but takes a moment before it can grab.",
		"El Gris reaparece delante de ti, pero tarda un instante en poder agarrar.",
	},
	{
		"Quando o Reptiliano se agacha, vai investir em linha reta: mude de direção.",
		"When the Reptilian crouches, it will charge in a straight line: change direction.",
		"Cuando el Reptiliano se agacha, va a embestir en línea recta: cambia de dirección.",
	},
	{
		"Melhore a Mochila-Jato na estação: leva mais criaturas e corre mais depressa.",
		"Upgrade the Jetpack at the station: carry more creatures and run faster.",
		"Mejora la mochila propulsora en la estación: llevas más criaturas y corres más rápido.",
	},
	{
		"Se um caçador apanhar você, a carga perde-se e volta para o planeta.",
		"If a hunter catches you, your cargo is lost and goes back to the planet.",
		"Si un cazador te atrapa, la carga se pierde y vuelve al planeta.",
	},
	{
		"Os Tall Whites só se mexem quando não está a olhar. Vire-se para eles!",
		"Tall Whites only move when you aren't looking. Turn to face them!",
		"Los Tall Whites solo se mueven cuando no miras. ¡Gírate hacia ellos!",
	},
	{
		"Os Orelhudos cercam em roda. Saia do círculo antes que se feche.",
		"The Big-Ears surround you in a ring. Get out of the circle before it closes.",
		"Los Orejudos rodean en círculo. Sal del círculo antes de que se cierre.",
	},
	{
		"As criaturas da savana valem o triplo das da Lua Poeira.",
		"Savanna creatures are worth triple the Dust Moon ones.",
		"Las criaturas de la sabana valen el triple que las de la Luna Polvo.",
	},
	{
		"Os embondeiros guardam água no tronco. Escondem-no bem dos Orelhudos.",
		"Baobabs store water in their trunks. They hide you well from the Big-Ears.",
		"Los baobabs guardan agua en el tronco. Te esconden bien de los Orejudos.",
	},
	{
		"A árvore-de-sangue-de-dragão tem seiva vermelha. Aqui, até os lagartos são dessa cor.",
		"The dragon blood tree has red sap. Here, even the lizards are that color.",
		"El árbol sangre de dragón tiene savia roja. Aquí, hasta los lagartos son de ese color.",
	},
	{
		"Caçadores nas rotas: nível {1} ({2:t}).{3}",
		"Hunters on the routes: level {1} ({2:t}).{3}",
		"Cazadores en las rutas: nivel {1} ({2:t}).{3}",
	},

	-- Avisos: frio, eventos e viagens ------------------------------------------------------------
	{
		"A nevasca congelou-o e a carga perdeu-se na neve!",
		"The blizzard froze you and your cargo was lost in the snow!",
		"¡La ventisca te congeló y la carga se perdió en la nieve!",
	},
	{
		"Está a congelar! A Roupa Polar ({1} CR, na Loja) protege do frio.",
		"You are freezing! The Polar Suit ({1} CR, in the Shop) protects from the cold.",
		"¡Te estás congelando! El Traje Polar ({1} CR, en la Tienda) protege del frío.",
	},
	{ "Um meteoro caiu em cima de você!", "A meteor fell right on you!", "¡Un meteoro te cayó encima!" },
	{ "A nevasca passou.", "The blizzard has passed.", "La ventisca pasó." },
	{
		"❄ Nevasca no Glacius! Frio a dobrar e pouca visibilidade, mas cavar agora dá criaturas mais raras. Use a Roupa Polar!",
		"❄ Blizzard on Glacius! Double cold and low visibility, but digging now gives rarer creatures. Wear the Polar Suit!",
		"❄ ¡Ventisca en Glacius! Doble frío y poca visibilidad, pero cavar ahora da criaturas más raras. ¡Usa el Traje Polar!",
	},
	{
		"🌪 Ventania na savana! O vento empurra e a poeira tapa a vista.",
		"🌪 Windstorm on the savanna! The wind pushes you and the dust blocks your view.",
		"🌪 ¡Vendaval en la sabana! El viento empuja y el polvo tapa la vista.",
	},
	{
		"{1:t} está bloqueada: melhore a Mochila-Jato para o nível {2} na estação.",
		"{1:t} is locked: upgrade the Jetpack to level {2} at the station.",
		"{1:t} está bloqueada: mejora la mochila propulsora al nivel {2} en la estación.",
	},
	{
		"Você caiu no espaço e a carga voltou para o planeta!",
		"You fell into space and your cargo went back to the planet!",
		"¡Caíste al espacio y la carga volvió al planeta!",
	},
	{
		"Faltam {1} CR para o portal. Ou vá a pé pela rota (cuidado com os ETs)!",
		"You need {1} more CR for the portal. Or walk the route (watch out for aliens)!",
		"Faltan {1} CR para el portal. ¡O ve a pie por la ruta (cuidado con los ETs)!",
	},
	{
		"Com carga, só dá para voltar pela rota. Cuidado com os ETs!",
		"With cargo, you can only go back by the route. Watch out for aliens!",
		"Con carga, solo se puede volver por la ruta. ¡Cuidado con los ETs!",
	},

	-- Avisos: cavar e laboratório ----------------------------------------------------------------
	{
		"Tem uma criatura nos braços: leve-a primeiro ao seu zoo.",
		"You are carrying a creature: take it to your zoo first.",
		"Llevas una criatura en brazos: llévala primero a tu zoo.",
	},
	{
		"Já tem uma criatura nos braços: leve-a primeiro ao seu zoo.",
		"You are already carrying a creature: take it to your zoo first.",
		"Ya llevas una criatura en brazos: llévala primero a tu zoo.",
	},
	{
		"Carga cheia! Leve as criaturas ao laboratório da estação.",
		"Cargo full! Take the creatures to the station lab.",
		"¡Carga llena! Lleva las criaturas al laboratorio de la estación.",
	},
	{
		"Criatura suja desenterrada! ({1}) Volte pela rota até o laboratório.",
		"Dirty creature dug up! ({1}) Go back along the route to the lab.",
		"¡Criatura sucia desenterrada! ({1}) Vuelve por la ruta hasta el laboratorio.",
	},
	{
		"Sem criaturas na carga. Vá cavar na Lua Poeira (portal roxo ou pela rota).",
		"No creatures in your cargo. Go dig on the Dust Moon (purple portal or by the route).",
		"Sin criaturas en la carga. Ve a cavar en la Luna Polvo (portal morado o por la ruta).",
	},
	{
		"⭐ Nível {1}! Há melhorias novas para comprar.",
		"⭐ Level {1}! There are new upgrades to buy.",
		"⭐ ¡Nivel {1}! Hay mejoras nuevas para comprar.",
	},
	{
		"{1} criatura(s) a descontaminar: prontas em {2} s.",
		"{1} creature(s) decontaminating: ready in {2} s.",
		"{1} criatura(s) descontaminándose: listas en {2} s.",
	},
	{ "Vendeu {1:d} por {2} CR.", "Sold {1:d} for {2} CR.", "Vendiste {1:d} por {2} CR." },
	{
		"Nenhuma criatura pronta para vender.",
		"No creature ready to sell.",
		"Ninguna criatura lista para vender.",
	},
	{
		"Nenhuma criatura pronta. Espere o laboratório terminar.",
		"No creature ready. Wait for the lab to finish.",
		"Ninguna criatura lista. Espera a que el laboratorio termine.",
	},
	{
		"Leve a criatura ao seu zoo (atrás da estação) e carregue E em qualquer sítio do lote para a soltar.",
		"Take the creature to your zoo (behind the station) and press E anywhere on your plot to release it.",
		"Lleva la criatura a tu zoo (detrás de la estación) y pulsa E en cualquier lugar del terreno para soltarla.",
	},

	-- Avisos: loja, melhorias e renascer ---------------------------------------------------------
	{ "Comprou: {1:t} (tem {2}).", "Bought: {1:t} (you have {2}).", "Compraste: {1:t} (tienes {2})." },
	{ "Obrigado pela compra: {1:t}!", "Thanks for your purchase: {1:t}!", "¡Gracias por la compra: {1:t}!" },
	{ "Passe ativado: {1:t}!", "Pass activated: {1:t}!", "¡Pase activado: {1:t}!" },
	{
		"Comprou o {1:t}! Já o tem vestido.",
		"You bought the {1:t}! You are already wearing it.",
		"¡Compraste el {1:t}! Ya lo llevas puesto.",
	},
	{
		"Faltam {1} CR para comprar: {2:t}.",
		"You need {1} more CR to buy: {2:t}.",
		"Faltan {1} CR para comprar: {2:t}.",
	},
	{ "Faltam {1} CR para o {2:t}.", "You need {1} more CR for the {2:t}.", "Faltan {1} CR para el {2:t}." },
	{
		"{1:t} já está no nível máximo!",
		"{1:t} is already at max level!",
		"¡{1:t} ya está al nivel máximo!",
	},
	{ "{1:t}: nível {2}!", "{1:t}: level {2}!", "¡{1:t}: nivel {2}!" },
	{
		"{1:t} nível {2} pede o nível {3}. Entregue criaturas ou suba de nível na Loja.",
		"{1:t} level {2} requires level {3}. Deliver creatures or level up in the Shop.",
		"{1:t} nivel {2} pide el nivel {3}. Entrega criaturas o sube de nivel en la Tienda.",
	},
	{
		"Faltam {1} CR para melhorar: {2:t}.",
		"You need {1} more CR to upgrade: {2:t}.",
		"Faltan {1} CR para mejorar: {2:t}.",
	},
	{
		"Para renascer, ponha primeiro todas as melhorias no nível máximo.",
		"To rebirth, first max out every upgrade.",
		"Para renacer, pon primero todas las mejoras al nivel máximo.",
	},
	{ "Faltam {1} CR para renascer.", "You need {1} more CR to rebirth.", "Faltan {1} CR para renacer." },
	{
		"♻️ Renasceu! Renascimento {1}: o zoo rende +{2}% para sempre. As melhorias recomeçam.",
		"♻️ Reborn! Rebirth {1}: your zoo earns +{2}% forever. Upgrades start over.",
		"♻️ ¡Renaciste! Renacimiento {1}: el zoo rinde +{2}% para siempre. Las mejoras empiezan de nuevo.",
	},

	-- Avisos: zoo --------------------------------------------------------------------------------
	{ "Este zoo não é seu.", "This zoo isn't yours.", "Este zoo no es tuyo." },
	{
		"Traga uma criatura do laboratório nos braços.",
		"Bring a creature from the lab in your arms.",
		"Trae una criatura del laboratorio en brazos.",
	},
	{
		"{1:d} já está do tamanho máximo!",
		"{1:d} is already at max size!",
		"¡{1:d} ya tiene el tamaño máximo!",
	},
	{
		"Faltam Créditos: a refeição custa {1} CR.",
		"Not enough Credits: the meal costs {1} CR.",
		"Faltan Créditos: la comida cuesta {1} CR.",
	},
	{
		"Revelado: {1:d}! +{2} CR/s. Pegue-a no laboratório.",
		"Revealed: {1:d}! +{2} CR/s. Pick it up at the lab.",
		"¡Revelado: {1:d}! +{2} CR/s. Recógela en el laboratorio.",
	},
	{
		"🏆 Todos os animais de {1:t}! +{2} CR e renda +{3}% para sempre.",
		"🏆 Every animal of {1:t}! +{2} CR and income +{3}% forever.",
		"🏆 ¡Todos los animales de {1:t}! +{2} CR e ingresos +{3}% para siempre.",
	},
	{
		"Animal novo descoberto: {1}! +{2} CR",
		"New animal discovered: {1}! +{2} CR",
		"¡Animal nuevo descubierto: {1}! +{2} CR",
	},
	{
		"Zoo cheio: melhore o Espaço do Zoo na estação ou venda uma criatura (tecla R ao pé dela).",
		"Zoo full: upgrade Zoo Space at the station or sell a creature (R key next to it).",
		"Zoo lleno: mejora el Espacio del Zoo en la estación o vende una criatura (tecla R junto a ella).",
	},
	{
		"💤 Seu zoo rendeu {1} CR em {2} fora ({3}% da renda, até {4} h).",
		"💤 Your zoo earned {1} CR in {2} away ({3}% of income, up to {4} h).",
		"💤 Tu zoo rindió {1} CR en {2} fuera ({3}% de los ingresos, hasta {4} h).",
	},
}

return T
