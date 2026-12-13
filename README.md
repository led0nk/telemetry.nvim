# telemetry.nvim

Browse observability backends from Neovim: Prometheus, Loki, Tempo and any
Prometheus exposition-format `/metrics` endpoint — as Telescope pickers that
render into plain text buffers.

Not a dashboard: the editor-side surface for the query APIs you already run.
Results land in buffers — greppable, yankable, with the exact query in the
buffer header.

## Install

[Lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "led0nk/telemetry.nvim",
  dependencies = { "nvim-telescope/telescope.nvim", "nvim-lua/plenary.nvim" },
  cmd = "Telemetry",
  opts = {
    sources = {
      -- one entry per backend instance, type identifies the provider module
      -- { type = "prometheus", name = "homelab", url = "http://localhost:9090" },
      -- { type = "loki",       name = "homelab", url = "http://localhost:3100" },
      -- { type = "tempo",      name = "homelab", url = "http://localhost:3200" },
      -- { type = "exposition", name = "benthos", url = "http://localhost:4195/metrics",
      --   insecure = true },  -- optional, skip TLS verification (private CA)
    },
  },
}
```

## Usage

`:Telemetry` opens the source picker, then drill down:

| Provider | Flow |
|---|---|
| prometheus | time window → metric name → instant query as a table buffer |
| loki | time window → label → value → stream → log lines buffer |
| tempo | time window → service → recent traces → span tree buffer |
| exposition | metric list → per-metric sample buffer (dev sources from `.telemetry.lua`) |

Result buffers: `q` closes, `R` re-runs the query that produced the buffer.

## Project-local dev sources

When you are developing a service that exposes a `/metrics` endpoint, drop
a one-line `.telemetry.lua` in the project root (searched upward from CWD):

```lua
return {
  { type = "exposition", name = "benthos-umh", url = "http://localhost:4195/metrics" },
}
```

Those sources appear in the same picker, marked `(dev)`.

## Status

v0.1.0 — see [docs/spec.md](docs/spec.md) for the design behind it.
Read-only: the plugin never writes to any backend.
