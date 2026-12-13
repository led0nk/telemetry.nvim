# Changelog

## 0.1.0 — 2026-12-13

First release. Provider modules for Prometheus (instant queries), Loki
(label → stream → log lines), Tempo (trace search → span tree) and any
raw /metrics exposition endpoint, including project-local `.telemetry.lua`
dev sources. All results render into plain text buffers with the query in
the header. Read-only.
