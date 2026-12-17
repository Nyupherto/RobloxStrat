# Abyssal Salvage (Roblox / Luau + Rojo)

Projeto Roblox estruturado em **Luau (`--!strict`)** com fluxo externo via **Rojo**, **Rokit** e **Wally**, seguindo arquitetura modular *Single-Script* (Services no servidor, Controllers no cliente e contratos/configurações compartilhadas), com base preparada para **Mobile-First**, telemetria nativa (`AnalyticsService`) e chat moderno (`TextChatService`).

## Pré-requisitos

- [Rokit](https://github.com/rojo-rbx/rokit) (gerenciador de ferramentas CLI)
- [Roblox Studio](https://create.roblox.com/) com o plugin **Rojo** instalado

## Setup Rápido

```bash
# 1. Instalar ferramentas do projeto (Rojo, Wally, Selene, StyLua)
rokit install

# 2. Instalar dependências Luau
wally install

# 3. Iniciar servidor Rojo para sincronizar com o Roblox Studio
rojo serve
```

> **Persistência (`ProfileStore`):** Instale o módulo oficial `ProfileStore` em `ServerPackages/ProfileStore` para ativar *Session Locking* em produção. O `DataService` já inclui contrato compatível e fallback local para testes iniciais.

## Estrutura de Pastas (Módulo 1 + Upgrade 1.5)

```text
default.project.json                      # Workspace com StreamingEnabled=true + árvore Rojo
src/
├── shared/
│   ├── Types.luau                        # Contratos Luau --!strict (Schema v2: RodEnchants, HoldRelic, ActiveBoosts)
│   ├── Config/
│   │   └── GameConfig.luau               # Constantes centrais (GROUP_ID, Server Size, Funil de Onboarding)
│   └── Net/
│       ├── Remotes.luau                  # Criação (Server) e lookup (Client) centralizados
│       └── RateLimiter.luau              # Proteção anti-spam por jogador e ação
├── server/
│   ├── init.server.luau                  # Bootstrapper determinístico (Init -> Start)
│   └── Services/
│       ├── PolicyComplianceService.luau  # Cache regional/etário do PolicyService
│       ├── TelemetryService.luau         # Wrapper seguro do AnalyticsService (Funnel + Economy Source/Sink)
│       ├── DataService.luau              # Persistência autoritativa, saldo, onboarding e reset dev no Studio
│       ├── AnnouncementService.luau      # Broadcasts de sistema e prova social (MythicCatch, GlobalWeather)
│       └── AdminService.luau             # Comandos administrativos travados por UserId numérico + Studio guard
└── client/
    ├── init.client.luau                  # Bootstrapper determinístico de Controllers
    └── Controllers/
        ├── DeviceController.luau         # Detecção Phone/Tablet/Desktop/Console e UIScale responsivo
        ├── StateController.luau          # Estado replicado (somente leitura no cliente)
        ├── FeedbackController.luau       # Feedback sensorial (HapticService, áudio dinâmico e camera shake)
        └── AnnouncementController.luau   # Exibição RichText segura no TextChatService (RBXSystem)
```

## Convenções de Código

- Todos os arquivos `.luau` usam `--!strict`.
- Toda regra crítica de jogo, economia e validação de entradas roda exclusivamente no **Server**.
- Toda entrada/saída de moeda deve passar por `DataService.AddCurrency` / `DataService.SpendCurrency` para garantir registro automático de `Source` / `Sink` na telemetria.
- Formatação via `stylua` e análise estática via `selene`.
