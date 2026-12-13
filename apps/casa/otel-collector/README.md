# OpenTelemetry Collector

Принимает OTLP (push): метрики отдаёт в Prometheus-формате для pull от vmagent,
трейсы — в Tempo по OTLP. Нужен приложениям без `/metrics` (RustFS) и как единая
точка приёма трейсов.

```
RustFS ──OTLP──> otel-collector:4318 ──Prometheus──> :8889 <──vmagent
Open WebUI ──OTLP/gRPC──> :4317
Envoy Gateway ──OTLP──> :4317 ──OTLP──> tempo:4317
```

Pipeline: `otlp` (gRPC 4317, HTTP 4318) → `prometheus` (8889,
`resource_to_telemetry_conversion`) и `otlp/tempo`; processors `memory_limiter`
и `batch`; `health_check` (13133).

## Подключение приложения

RustFS шлёт OTLP через `RUSTFS_OBS_ENDPOINT`; Open WebUI — через `ENABLE_OTEL*`.

Новому сервису нужен **FQDN** коллектора
`http://otel-collector.monitoring.svc.cluster.local:4318` (HTTP) или `:4317`
(gRPC): короткое имя резолвится только в `monitoring`. Затем namespace — в
`platform/casa/monitoring/manifests/networkpolicy.yaml` на порты 4317/4318.
Отдельный scrape-job не нужен: метрики придут в job `otel-collector`.

Проверка — в `RUNBOOK.md`.
