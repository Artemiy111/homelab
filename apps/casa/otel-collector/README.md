# OpenTelemetry Collector

Принимает OTLP (push): метрики отдаёт в Prometheus-формате для pull от vmagent,
трейсы — в Tempo по OTLP. Нужен приложениям без `/metrics` (RustFS) и как единая
точка приёма трейсов.

```
RustFS ──OTLP──> otel-collector:4318 ──Prometheus──> :8889 <──vmagent
Open WebUI ──OTLP/gRPC──> :4317
Envoy Gateway ──OTLP──> :4317 ──OTLP──> tempo:4317
```

Pipeline: `otlp` (gRPC 4317, HTTP 4318) → `prometheus` (8889) и `otlp/tempo`;
processors `memory_limiter` и `batch`; `health_check`; self-метрики коллектора
отдаются отдельным pull-ридером и скрейпятся как `job="otel-collector"`.

## Решения и грабли

- **В лейблы попадают только `service.name` и `service.namespace`** — при
  включении всех resource-атрибутов экспорт падал на метриках RustFS, где имя
  атрибута совпадало с лейблом точки данных, а в серии попадали pod IP, PID и
  версия приложения.
- **Скрейп идёт с `honorLabels: true`** — `job` равен `service.name` источника
  (`rustfs`, `open-webui`, …). Без этого всё лежит в `job="otel-collector"`, а
  настоящая идентичность уезжает в `exported_job`, и запросы по `job="rustfs"`
  молча пусты.
- **Span-метрики отдаются отдельным экспортёром и портом** — у них свой набор
  лейблов из dimensions коннектора, а предохранитель по кардинальности и
  `series_expiration` действуют только на этот поток.

## Ограничения

- `instance` есть только у источников, которые шлют `service.instance.id`
  (сейчас это RustFS). Остальные приходят без `instance` — SDK его не передаёт.
- Метрики доставляются pull'ом через коллектор, поэтому для источников без
  `service.instance.id` `instance` в `exported_instance` — это адрес пода
  коллектора: его рестарт создаёт новый набор серий. Push по OTLP этого бы не
  давал.

## Подключение приложения

RustFS шлёт OTLP через `RUSTFS_OBS_ENDPOINT`; Open WebUI — через `ENABLE_OTEL*`.

Новому сервису нужен **FQDN** коллектора
`http://otel-collector.monitoring.svc.cluster.local:4318` (HTTP) или `:4317`
(gRPC): короткое имя резолвится только в `monitoring`. Затем namespace — в
`platform/casa/monitoring/manifests/networkpolicy.yaml` на порты 4317/4318.
Отдельный scrape-job не нужен: `job` в метриках будет равен `service.name`
приложения.

Проверка — в `RUNBOOK.md`.
