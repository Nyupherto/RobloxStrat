# Abyssal Salvage (Roblox / Luau + Rojo)

Projeto completo em **Luau (`--!strict`)** com fluxo externo via **Rojo 7.4**, **Rokit**, **Wally**, **Selene** e **StyLua**, estruturado em arquitetura modular *Single-Script* (Services no servidor, Controllers no cliente e configurações *data-driven* compartilhadas).

## Pré-requisitos

- [Rokit](https://github.com/rojo-rbx/rokit)
- [Roblox Studio](https://create.roblox.com/) (para abrir o `.rbxlx` gerado ou sincronizar via plugin Rojo)

## Build & Execução Rápida

```bash
# 1. Instalar ferramentas do projeto (Rojo, Wally, Selene, StyLua)
rokit install

# 2. Instalar dependências Luau
wally install

# 3. Validar qualidade estática e gerar o arquivo jogável (.rbxlx)
selene src
rojo build -o AbyssalSalvage.rbxlx

# (Opcional) Sincronizar ao vivo com o Roblox Studio
rojo serve
```

> **Greybox 3D Automático:** Ao abrir `AbyssalSalvage.rbxlx` no Roblox Studio e pressionar **Play (F5)**, o `WorldBootstrapService` gera automaticamente o Cais Central, o Balcão do Mercador, as 3 Zonas de Profundidade, as 12 Balsas/Galerias com Pedestais e os 24 modelos base das Relíquias caso ainda não existam no mapa.

## Estrutura de Pastas (v1.0 Completa — Módulos 1 a 5)

```text
default.project.json                      # Workspace (StreamingEnabled=true) + árvore Rojo
src/
├── shared/
│   ├── Types.luau                        # Contratos Luau --!strict (Schema v2)
│   ├── Config/
│   │   ├── GameConfig.luau               # GROUP_ID, Server Size, Friend Boost e Funil de Onboarding
│   │   ├── RelicsConfig.luau             # 24 relíquias em 3 zonas de profundidade
│   │   ├── MutationsConfig.luau          # 6 mutações procedurais com multiplicadores e VFX
│   │   ├── RodsConfig.luau               # 5 sondas + 4 encantamentos (Coin Sink)
│   │   ├── ZonesConfig.luau              # 3 zonas de profundidade com coordenadas e desbloqueio
│   │   ├── WeatherConfig.luau            # Climas naturais (ciclo 45m) + Tempestade Cósmica
│   │   ├── MonetizationConfig.luau       # Definições técnicas de Gamepasses, DevProducts e Forever Pack
│   │   └── RetentionConfig.luau          # Daily Streak, Baús de Sessão, Codes, Totens e Season Pass (30 níveis)
│   ├── Util/
│   │   ├── WeightedRandom.luau           # Sorteio ponderado determinístico
│   │   └── RelicValueCalc.luau           # Cálculo de valor de venda, renda passiva e formatação
│   └── Net/
│       ├── Remotes.luau                  # Criação (Server) e lookup (Client) centralizados
│       └── RateLimiter.luau              # Proteção anti-spam por jogador e ação
├── server/
│   ├── init.server.luau                  # Bootstrapper determinístico (Init -> Start) + injeção de hooks
│   └── Services/
│       ├── WorldBootstrapService.luau    # Construtor 3D Greybox automático + templates de relíquias
│       ├── PolicyComplianceService.luau  # Cache regional/etário do PolicyService
│       ├── TelemetryService.luau         # Wrapper do AnalyticsService (Funnel + Economy Source/Sink)
│       ├── DataService.luau              # Persistência ProfileStore (Session Lock, saldo, inventário)
│       ├── AnnouncementService.luau      # Broadcasts globais de prova social e eventos
│       ├── WeatherService.luau           # Relógio determinístico + fila prioritária de climas invocados
│       ├── SalvageService.luau           # Extração autoritativa (SessionToken, MinDuration), Hold Relic e Loja
│       ├── GalleryService.luau           # Alocação de balsas, pedestais 6->12 e renda passiva com cap 4h
│       ├── MonetizationService.luau      # ProcessReceipt idempotente, Gamepasses, Gift e Forever Pack
│       ├── RetentionService.luau         # Streaks, Baús de Sessão, Friend Boost, Grupo, Codes e Season Pass
│       ├── TradeService.luau             # Trocas atômicas (lock duplo, countdown 3s, PolicyService)
│       └── AdminService.luau             # Comandos administrativos travados por UserId numérico + Studio guard
└── client/
    ├── init.client.luau                  # Bootstrapper determinístico de Controllers
    └── Controllers/
        ├── DeviceController.luau         # Detecção Phone/Tablet/Desktop/Console e UIScale responsivo
        ├── StateController.luau          # Estado replicado (somente leitura no cliente)
        ├── FeedbackController.luau       # HapticService, áudio dinâmico e camera shake
        ├── AnnouncementController.luau   # Mensagens RichText seguras no TextChatService (RBXSystem)
        ├── WeatherVisualController.luau  # Iluminação dinâmica (Lighting Tween) e banner de clima
        ├── GalleryVisualController.luau  # Troféus 3D procedurais nos pedestais (sem carga no servidor)
        ├── SalvageController.luau        # Minigame 60fps Mobile-First + Beam de onboarding FTUE
        ├── TradeController.luau          # Interface responsiva de convites e trocas
        └── HUDController.luau            # HUD, Mochila, Sondas/Zonas/Totens, Catálogo 0/24, Loja e Prêmios
```

## Qualidade & Validação

- 100% dos módulos `.luau` utilizam `--!strict`.
- Validado com `selene src` (**0 errors, 0 warnings**) e formatado com `stylua`.
- Toda regra econômica, validação de entradas e persistência roda exclusivamente no **Server**.
