# Abyssal Salvage (Roblox / Luau + Rojo)

Projeto em **Luau (`--!strict`)** com fluxo externo via **Rojo 7.4**, **Rokit**, **Wally**, **Selene** e **StyLua**, estruturado em arquitetura modular *Single-Script* (Services autoritativos no servidor, Controllers reativos no cliente e configurações *data-driven* compartilhadas).

## Destaques Técnicos (v1.0 RC)

- **Identidade Visual Náutica Artesanal (`UITheme`):** Paleta própria em **madeira de casco (mogno), latão envelhecido, creme de pergaminho e azul-petróleo oceânico** com textura de pranchas, rebites metálicos, fonte `FredokaOne`, contornos `UIStroke` e animações tácteis de mola (`Back.Out`).
- **Mobile-First 10/10 (`DeviceController` + `HUDController`):** Modais 100% responsivos via `Scale` + `UISizeConstraint`, gaveta recolhível `☰ MENU` em 2 colunas acima do Thumbstick em dispositivos Touch, botão `LANÇAR SONDA` ergonômico e zero conflitos com a Topbar nativa ou botão de pulo.
- **Árvore de Evolução Hexagonal com Fog of War (`SkillTreeConfig` + `SkillTreeService` + `SkillTreeController`):** 19 nós hexagonais em 3 ramos (*Navegação & Barcos*, *Economia & Mochila*, *Pesca & Sorte*) alimentados pela economia de **Pérolas (`⭐`)** obtidas em capturas Raras+, Level Ups e Segredos.
- **Áudio & Mixer 3 Canais Verificado (`AudioConfig` + `AudioController`):** Música única relaxante para todo o mundo, ondas oceânicas e rastro de barco via ProSoundEffects, 13 efeitos sonoros verificados no Creator Store (splash, whoosh, chimes de raridade, moedas, baú de madeira) e painel de mixer independente (*Música / Ambiente / SFX*).
- **Continente Costeiro Marítimo (`1.400+ studs`):** 5 Biomas distintos (*Porto de Solis*, *Lagoon de Coral & Ruínas de Atlante*, *Caldeira de Obsidiana*, *Trincheira Abissal & Templo do Eclipse* e o subterrâneo secreto *Santuário Astral*), Rosa dos Ventos em arenito/latão, Mercador, Forja Arcana com encantamento por proximidade, Placa 3D `PRÓXIMO UPDATE` ligada ao `ExperienceNotificationService` e Marina de Galerias com destaque dourado na balsa do jogador (micro-servidores calibrados para `MaxPlayers = 6`).
- **Barcos Pilotáveis & Baú com Clique Direto (`BoatsConfig` + `BoatService`):** 4 embarcações compráveis com porão de carga (`4 → 40`), física estabilizada sem piruetas (`AlignPosition` + `AlignOrientation` + `LinearVelocity`), passagem fluida pelos portões via `PhysicsService` e **`ClickDetector` direto no baú** (com destaque `SelectionBox` ao passar o mouse e sem disputar `[E]` com portões).
- **Retenção & LiveOps:** 45 Relíquias (40 de bioma + 5 exclusivas de Eventos de Área), 15 Segredos exploráveis, Combos consecutivos de captura (`1x → 25x`), Widget fixo de contagem regressiva de Eventos, Banners contextuais de Upgrade (`NudgeController`), Forever Pack, Passes/VIP com banner âncora e conformidade completa com `PolicyService`.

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
│   │   ├── AudioConfig.luau                    # Trilha global, ondas/rastro e 13 SFX verificados
│   │   ├── ZonesConfig.luau                    # 5 Biomas marítimos, limites Z e atmosfera
│   │   ├── RelicsConfig.luau                   # 45 relíquias (40 por bioma + 5 exclusivas de Eventos)
│   │   ├── MutationsConfig.luau                # 6 mutações procedurais
│   │   ├── RodsConfig.luau                     # 6 sondas + encantamentos na Forja Arcana
│   │   ├── BoatsConfig.luau                    # 4 barcos compráveis com capacidade de carga
│   │   ├── SkillTreeConfig.luau                # 19 nós hexagonais (coordenadas axiais Q, R)
│   │   ├── ExplorationConfig.luau              # 15 Segredos físicos + 5 Eventos de Área
│   │   ├── WeatherConfig.luau                  # Climas globais naturais e invocáveis
│   │   ├── MonetizationConfig.luau             # Definições técnicas de Passes, VIP e DevProducts
│   │   └── RetentionConfig.luau                # Streaks, Baús de Sessão, Codes, Totens e Season Pass
│   ├── Util/
│   │   ├── WeightedRandom.luau                 # Sorteio ponderado determinístico
│   │   └── RelicValueCalc.luau                 # Fórmulas de venda, renda passiva e formatação
│   └── Net/
│       ├── Remotes.luau                        # RemoteEvents centralizados
│       └── RateLimiter.luau                    # Proteção anti-spam por jogador
├── server/
│   ├── init.server.luau                        # Bootstrapper determinístico
│   └── Services/
│       ├── WorldBootstrapService.luau          # Terreno/Água real, 5 Biomas, Vila, Placa Update e Marina
│       ├── PolicyComplianceService.luau        # Cache regional/etário do PolicyService
│       ├── TelemetryService.luau               # Wrapper do AnalyticsService
│       ├── DataService.luau                    # Persistência ProfileStore + migração segura
│       ├── AnnouncementService.luau            # Broadcasts globais no servidor
│       ├── WeatherService.luau                 # Climas globais sincronizados
│       ├── AreaEventService.luau               # Hotspots dinâmicos na água de cada bioma
│       ├── ExplorationService.luau             # 15 Segredos, Portões, Pérolas e Anti-Noclip
│       ├── SkillTreeService.luau               # Compra autoritativa de nós da Árvore Hexagonal
│       ├── BoatService.luau                    # Barcos, física zero-flip e ClickDetector no Baú
│       ├── SalvageService.luau                 # Arremesso, Combos, Pérolas e perfis por raridade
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
        ├── AudioController.luau                # Mixer 3 canais (Música / Ambiente / SFX)
        ├── StateController.luau                # Estado replicado no cliente
        ├── FeedbackController.luau             # HapticService, brilho de borda e SFX táteis
        ├── AnnouncementController.luau         # Mensagens RichText seguras no TextChatService
        ├── WeatherVisualController.luau        # Transição de clima global e pílula náutica
        ├── ExplorationVisualController.luau    # Portões client-side, Farol, Sprint e Placa Update
        ├── AreaEventVisualController.luau      # Vórtices 3D + Timer fixo de Eventos no HUD
        ├── GalleryVisualController.luau        # Troféus 3D + destaque dourado na sua balsa
        ├── SalvageController.luau              # Minigame 60fps, Streak Combo, Beam FTUE e Guia
        ├── SkillTreeController.luau            # Grade Hexagonal interativa com Fog of War (?)
        ├── NudgeController.luau                # Banners contextuais de próximo upgrade disponível
        ├── TradeController.luau                # UI náutica de trocas com miniaturas 3D
        └── HUDController.luau                  # HUD Náutico, Gaveta Mobile, Loja VIP e Mixer de Áudio
```
