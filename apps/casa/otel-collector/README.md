# OpenTelemetry Collector

Принимает OTLP (push) и раздаёт телеметрию по бэкендам: метрики уходят в
VictoriaMetrics remote write, трейсы в Tempo, логи в Loki. Нужен приложениям без
`/metrics` (RustFS) и как единая точка приёма трейсов.

```
RustFS      ──OTLP/HTTP──> :4318 ──remote write──> victoriametrics
Open WebUI  ──OTLP/gRPC──> :4317 ──remote write──> victoriametrics
Envoy GW    ──OTLP/gRPC──> :4317 ──OTLP──────────> tempo
```

Pipeline: `otlp` (gRPC 4317, HTTP 4318) → `prometheusremotewrite` и `otlp/tempo`;
processors `memory_limiter`, `filter/rustfs-dup`, `transform/service_labels`,
`batch`; `health_check`; self-метрики отдаются отдельным pull-ридером и
скрейпятся как `job="otel-collector"`.

## Решения и грабли

- **Метрики уходят remote write, а не pull'ом через prometheus-экспортёр.**
  При pull'е целью скрейпа был под коллектора, и оператор вешал на каждую серию
  его `pod`, `container` и `namespace`. Имя пода меняется на каждом rollout,
  поэтому все метрики приложений получали новую идентичность, а `rate` и
  `increase` молча теряли историю до последнего деплоя.
- **Лейблы берутся из resource-атрибутов явно.** `job` — из `service.name`,
  `instance` — из `service.instance.id`, `cluster` — из `external_labels`
  экспортёра. Остальные resource-атрибуты в лейблы не попадают, поэтому pod IP,
  PID и версия приложения не раздувают серии и не создают новые при апгрейде.
- **Span-метрики идут через тот же экспортёр.** Коннектор `span_metrics` отдаёт
  их в отдельный pipeline, но набор лейблов у них общий с метриками приложений.

## Ограничения

- `instance` есть только у источников, которые шлют `service.instance.id`
  (сейчас это RustFS). У остальных его нет: в push-модели нет цели, чей адрес
  можно было бы подставить.
- Очередь remote write живёт в памяти: рестарт коллектора теряет то, что не
  успело уйти. Персистентная очередь требует тома.

## Подключение приложения

RustFS шлёт OTLP через `RUSTFS_OBS_ENDPOINT`; Open WebUI — через `ENABLE_OTEL*`.

Новому сервису нужен **FQDN** коллектора
`http://otel-collector.monitoring.svc.cluster.local:4318` (HTTP) или `:4317`
(gRPC): короткое имя резолвится только в `monitoring`. Затем namespace — в
`platform/casa/monitoring/manifests/networkpolicy.yaml` на порты 4317/4318.
Скрейп не нужен: `job` в метриках будет равен `service.name` приложения.

Проверка — в `RUNBOOK.md`.
