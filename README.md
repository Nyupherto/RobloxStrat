# Abyssal Salvage (Roblox / Luau + Rojo)

Projeto em **Luau (`--!strict`)** com fluxo externo via **Rojo 7.4**, **Rokit**, **Wally**, **Selene** e **StyLua**, estruturado em arquitetura modular *Single-Script* (Services autoritativos no servidor, Controllers reativos no cliente e configurações *data-driven* compartilhadas).

## Destaques Técnicos (v1.1)

- **Identidade Visual Náutica Artesanal & Menu Top-Grossing (`UITheme` + `HUDController`):** Paleta própria em **madeira de casco (mogno), latão envelhecido, creme de pergaminho e azul-petróleo oceânico** com textura de pranchas, rebites metálicos, fonte `FredokaOne`, `UIStroke`, animações de mola (`Back.Out`), **Grade Compacta 2×2 Esquerda (Core)** + **Barra Meta Direita Recolhível** e **6 setas 3D douradas animadas (FTUE)** com anel pulsante no destino.
- **Clima Pôr do Sol Havaí + Biomas Vivos (`WorldBootstrapService` + `ExplorationVisualController`):** Skybox tropical customizada + `Clouds` volumétricas + `SunRays` (`ClockTime = 17.1`) no Arquipélago de Solis, com transições *client-side* suaves de **cor da água, atmosfera e iluminação** por área: **Caverna de Cristais** escura com claraboias e drusas de brilho controlado (`Bloom.Threshold = 1.55`), **Caldeira Termal** com vapor e **chuva de bolas de magma**, **Templo do Eclipse** monumental em 3 platôs com arcos ogivais e **Observatório Astral**.
- **Portões Físicos 3D Articulados + Cutscenes In-Engine de 4s (`CutsceneController`):** Cada bioma possui portão físico temático real (portas duplas de rocha/cristal, comporta vulcânica que afunda soltando vapor, lajes góticas rúnicas e anéis estelares dourados) aberto em cutscene local de `4.0s` (com botão **Pular** e failsafe de câmera em `4.5s`). Colisão `Default × BiomeGate` desativada no servidor para passagem 100% limpa de barcos novos.
- **Áudio Verificado com Roldana Dinâmica & Eco Real por Bioma (`AudioConfig` + `AudioController`):** Música global calma contínua, som contínuo de **roldana/carretilha mecânica** modulado pelo progresso/perda no minigame (sem `BiteAlert` redundante), **crossfade de 2.5s no som ambiente**, **`ReverbSoundEffect` de caverna/catedral**, filtro subaquático e ecos/brilhos posicionais 3D ao longe.
- **Arquipélago, Cavernas Submersas, Fôlego & Coleta à Mão (`DivingController` + `ForagingService`):** 4 ilhotas tropicais ao redor de Porto de Solis, 3 grutas submersas com **6 Fendas de Bolhas de Oxigênio** (`AirBubbleVent`), barra náutica de **Fôlego (`🫧`)** expansível via Árvore Hexagonal (21 nós com Fog of War) e **15 pontos de coleta manual** de relíquias no fundo do mar.
- **Progressão Exponencial, 4 Barcos Esculpidos & 15 Segredos Reais:** Curva exponencial `1× → 5× → 22× → 95× → 400×`, portões multi-requisito (compatíveis com saves), 4 embarcações com silhuetas exclusivas (`ModelStreamingMode = Atomic`) + `ClickDetector` direto no baú de carga, 15 modelos únicos de segredos ancorados no solo por raycast (sem placas de longe) e Gamepass **Mercador Portátil** (venda grátis no cais; oferta transparente em alto-mar).

## Build & Execução Rápida

```bash
rokit install
wally install
stylua src
selene src
rojo build -o AbyssalSalvage.rbxlx
```

## Estrutura de Pastas

```text
default.project.json                            # Workspace (StreamingEnabled=true) + árvore Rojo
src/
├── shared/
│   ├── Types.luau                              # Contratos Luau --!strict
│   ├── Config/
│   │   ├── GameConfig.luau                     # Constantes centrais, MaxPlayers=6 e etapas do funil
│   │   ├── AudioConfig.luau                    # Trilha global, roldana, mergulho, ambientes c/ Reverb e 15 SFX
│   │   ├── ZonesConfig.luau                    # 5 Biomas, limites Z, água/horário local e travas multi-requisito
│   │   ├── RelicsConfig.luau                   # 45 relíquias com curva exponencial (1x -> 400x) + 5 de Eventos
│   │   ├── MutationsConfig.luau                # 6 mutações procedurais
│   │   ├── RodsConfig.luau                     # 6 sondas + encantamentos na Forja Arcana
│   │   ├── BoatsConfig.luau                    # 4 barcos esculpidos com capacidade de carga (4 -> 40)
│   │   ├── SkillTreeConfig.luau                # 21 nós hexagonais (Navegação, Mergulho, Economia e Pesca)
│   │   ├── ExplorationConfig.luau              # 15 Segredos temáticos + 5 Eventos de Área exclusivos
│   │   ├── WeatherConfig.luau                  # Climas globais (Pôr do Sol Tropical -> Tempestade Cósmica)
│   │   ├── MonetizationConfig.luau             # Passes (incl. Mercador Portátil), VIP e DevProducts
│   │   └── RetentionConfig.luau                # Streaks, Baús de Sessão, Codes, Totens e Season Pass
│   ├── Util/
│   │   ├── WeightedRandom.luau                 # Sorteio ponderado determinístico
│   │   └── RelicValueCalc.luau                 # Fórmulas de venda, renda passiva calibrada e formatação
│   └── Net/
│       ├── Remotes.luau                        # RemoteEvents centralizados (incl. GateCutscene e ForageAction)
│       └── RateLimiter.luau                    # Proteção anti-spam por jogador
├── server/
│   ├── init.server.luau                        # Bootstrapper determinístico
│   └── Services/
│       ├── WorldBootstrapService.luau          # Arquipélago, 5 Biomas, 4 Portões Físicos, 3 Grutas Submersas e 15 Segredos
│       ├── PolicyComplianceService.luau        # Cache regional/etário do PolicyService
│       ├── TelemetryService.luau               # Wrapper do AnalyticsService
│       ├── DataService.luau                    # Persistência ProfileStore + migração segura
│       ├── AnnouncementService.luau            # Broadcasts globais no servidor
│       ├── WeatherService.luau                 # Climas globais sincronizados
│       ├── AreaEventService.luau               # Hotspots dinâmicos na água de cada bioma
│       ├── ExplorationService.luau             # 15 Segredos, Portões multi-requisito, Cutscene e Anti-Noclip
│       ├── ForagingService.luau                # Coleta manual autoritativa nas 3 cavernas submersas
│       ├── SkillTreeService.luau               # Compra autoritativa de nós da Árvore Hexagonal
│       ├── BoatService.luau                    # 4 barcos esculpidos Atomic, física zero-flip e ClickDetector no Baú
│       ├── SalvageService.luau                 # Arremesso, Combos, Pérolas e validação de venda (Porto vs Portátil)
│       ├── GalleryService.luau                 # Marina de Balsas, pedestais 6->12 e renda passiva
│       ├── MonetizationService.luau            # ProcessReceipt idempotente, Passes e Gifts
│       ├── RetentionService.luau               # Streaks, Baús, Friend Boost, Codes e Season Pass
│       ├── TradeService.luau                   # Trocas atômicas seguras
│       └── AdminService.luau                   # Ferramentas administrativas travadas por UserId
└── client/
    ├── init.client.luau                        # Bootstrapper determinístico de Controllers
    ├── Util/
    │   ├── UITheme.luau                        # Design System Náutico (Madeira/Latão/Turquesa + Spring)
    │   └── ViewportPreview.luau                # Miniaturas 3D ao vivo (Relíquias e Sondas)
    └── Controllers/
        ├── DeviceController.luau               # Detecção mobile/desktop, UIScale e ZIndex Sibling
        ├── AudioController.luau                # Mixer 3 canais, Roldana dinâmica, Reverb/Eco por bioma e Mergulho
        ├── StateController.luau                # Estado replicado no cliente
        ├── FeedbackController.luau             # HapticService, brilho de borda e SFX táteis
        ├── AnnouncementController.luau         # Mensagens RichText seguras no TextChatService
        ├── WeatherVisualController.luau        # Transição de clima global e pílula náutica
        ├── CutsceneController.luau             # Cutscenes in-engine de 4s ao abrir portões físicos (c/ Pular + failsafe)
        ├── ExplorationVisualController.luau    # Portões físicos, água/clima local por bioma, Farol, Sprint e Placa Update
        ├── DivingController.luau               # Barra de Fôlego submerso, empuxo seguro e Fendas de Bolhas
        ├── AreaEventVisualController.luau      # Vórtices 3D, Chuva de Magma Termal e Timer fixo de Eventos
        ├── GalleryVisualController.luau        # Troféus 3D + destaque dourado na sua balsa
        ├── SalvageController.luau              # Minigame 60fps c/ Roldana, Streak Combo e Setas 3D douradas FTUE
        ├── SkillTreeController.luau            # Grade Hexagonal interativa (21 nós) com Fog of War (?)
        ├── NudgeController.luau                # Banners contextuais de próximo upgrade disponível
        ├── TradeController.luau                # UI náutica de trocas com miniaturas 3D
        └── HUDController.luau                  # HUD Náutico, Menu 2x2 + Meta recolhível, Mercador Portátil e Mixer
```
