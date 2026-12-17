# Abyssal Salvage (Roblox / Luau + Rojo)

Projeto Roblox estruturado em **Luau (`--!strict`)** com fluxo externo via **Rojo**, **Rokit** e **Wally**, seguindo arquitetura modular *Single-Script* (Services no servidor, Controllers no cliente e contratos/configurações compartilhadas).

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

> **Persistência (`ProfileStore`):** Instale o módulo oficial `ProfileStore` em `ServerPackages/ProfileStore` para ativar *Session Locking* em produção. O `DataService` já inclui contrato compatível e fallback de desenvolvimento local para testes iniciais.

## Estrutura de Pastas

```text
src/
├── shared/
│   ├── Types.luau                # Contratos de tipos Luau (--!strict)
│   └── Net/
│       ├── Remotes.luau          # Criação (Server) e lookup (Client) centralizados
│       └── RateLimiter.luau      # Proteção anti-spam por jogador e ação
├── server/
│   ├── init.server.luau          # Bootstrapper determinístico (Init -> Start)
│   └── Services/
│       ├── DataService.luau      # Persistência autoritativa e controle de saldo
│       └── PolicyComplianceService.luau # Cache regional/etário do PolicyService
└── client/
    ├── init.client.luau          # Bootstrapper determinístico de Controllers
    └── Controllers/
        └── StateController.luau  # Estado replicado (somente leitura no cliente)
```

## Convenções de Código

- Todos os arquivos `.luau` usam `--!strict`.
- Toda regra crítica de jogo, economia e validação de entradas roda exclusivamente no **Server**.
- Formatação via `stylua` e análise estática via `selene`.
