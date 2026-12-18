# Abyssal Salvage (Roblox / Luau + Rojo)

Projeto completo em **Luau (`--!strict`)** com fluxo externo via **Rojo 7.4**, **Rokit**, **Wally**, **Selene** e **StyLua**, estruturado em arquitetura modular *Single-Script* (Services no servidor, Controllers no cliente e configurações *data-driven* compartilhadas).

## Destaques Técnicos (v2.0 — Mundo Monumental & Exploração)

- **Continente Costeiro em Fjord (`2.400+ studs`):** 5 Biomas distintos (*Porto de Solis*, *Lagoon de Coral & Ruínas de Atlante*, *Caldeira de Obsidiana*, *Trincheira Abissal & Templo do Eclipse* e o subterrâneo secreto *Santuário Astral*) gerados com Terreno Real (`workspace.Terrain`), oclusão por muralhas de cânion e rede completa de pontes/passarelas.
- **Barreiras Físicas & Anti-Bypass:** Portões místicos que dissolvem localmente por cliente após desbloqueio + validação espacial no servidor.
- **Exploração & Segredos (`15 Artefatos`):** Escondidos em cavernas, trilhas no farol, arcos de coral e ruínas; concedem bônus permanente de sorte e destravam o 5º Bioma Secreto e a 6ª Sonda (*Cetro Astral*).
- **Eventos Vivos de Área (Hotspots na Água):** Vórtices físicos dinâmicos em cada bioma com multiplicadores locais de sorte e mutação.
- **Pesca Físicamente Vinculada à Água:** Verificação real de voxels de água + raycast no servidor, Sonda 3D na mão, linha curva (`Beam`) e boia luminosa na superfície.
- **UI Dark-Glass + Miniaturas 3D (`ViewportFrame`):** Zero sobreposição com a Topbar do Roblox, corrida (`LeftShift` / botão Mobile) e pré-visualização 3D das 40 Relíquias e 6 Sondas.

## Build & Execução Rápida

```bash
rokit install
wally install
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
│   │   ├── GameConfig.luau                     # Constantes centrais e etapas do funil
│   │   ├── ZonesConfig.luau                    # 5 Biomas monumentais, limites Z e atmosfera
│   │   ├── RelicsConfig.luau                   # 40 relíquias exclusivas (8 por bioma)
│   │   ├── MutationsConfig.luau                # 6 mutações procedurais
│   │   ├── RodsConfig.luau                     # 6 sondas (incluindo Cetro Astral) + encantamentos
│   │   ├── ExplorationConfig.luau              # 15 Segredos físicos + 5 Eventos Locais de Área
│   │   ├── WeatherConfig.luau                  # Climas globais naturais e invocáveis
│   │   ├── MonetizationConfig.luau             # Definições técnicas de Passes e DevProducts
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
│       ├── WorldBootstrapService.luau          # Terreno/Água real, 5 Biomas, Portões, Marina e 15 Segredos
│       ├── PolicyComplianceService.luau        # Cache regional/etário do PolicyService
│       ├── TelemetryService.luau               # Wrapper do AnalyticsService
│       ├── DataService.luau                    # Persistência ProfileStore + controle de inventário/segredos
│       ├── AnnouncementService.luau            # Broadcasts globais no servidor
│       ├── WeatherService.luau                 # Climas globais sincronizados
│       ├── AreaEventService.luau               # Hotspots dinâmicos na água de cada bioma
│       ├── ExplorationService.luau             # Coleta autoritativa dos 15 Segredos + Portões + Anti-Noclip
│       ├── SalvageService.luau                 # Validação voxel de água, rig 3D (Sonda/Linha/Boia) e Loja
│       ├── GalleryService.luau                 # Marina de Balsas, pedestais 6->12 e renda passiva
│       ├── MonetizationService.luau            # ProcessReceipt idempotente, Passes e Gifts
│       ├── RetentionService.luau               # Streaks, Baús, Friend Boost, Codes e Season Pass
│       ├── TradeService.luau                   # Trocas atômicas seguras
│       └── AdminService.luau                   # Ferramentas administrativas travadas por UserId
└── client/
    ├── init.client.luau                        # Bootstrapper determinístico de Controllers
    ├── Util/
    │   └── ViewportPreview.luau                # Miniaturas 3D ao vivo (Relíquias e Sondas)
    └── Controllers/
        ├── DeviceController.luau               # Detecção mobile/desktop e UIScale
        ├── StateController.luau                # Estado replicado no cliente
        ├── FeedbackController.luau             # HapticService, áudio e camera shake
        ├── AnnouncementController.luau         # Mensagens RichText seguras no TextChatService
        ├── WeatherVisualController.luau        # Transição de clima global e banner
        ├── ExplorationVisualController.luau    # Portões client-side, atmosfera por bioma, Sprint e Farol
        ├── AreaEventVisualController.luau      # Vórtices 3D animados dos eventos de área
        ├── GalleryVisualController.luau        # Troféus 3D procedurais nos pedestais
        ├── SalvageController.luau              # Minigame 60fps Mobile-First + Beam FTUE
        ├── TradeController.luau                # UI de trocas com miniaturas 3D
        └── HUDController.luau                  # HUD Dark-Glass, Mochila, Sondas, Explorar 0/15 e Catálogo 0/40
```
