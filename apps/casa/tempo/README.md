# Tempo

Хранилище трейсов. Принимает OTLP от `otel-collector` и отдаёт трейсы Grafana
как datasource. Развёрнут в namespace `monitoring` рядом с остальным стеком
наблюдаемости.

```
Envoy Gateway ──OTLP/gRPC:4317──> otel-collector ──OTLP/gRPC:4317──> tempo <── Grafana
```

Приложения отдают трейсы в `otel-collector` по OTLP; отдельный приёмник у Tempo
наружу не публикуется. Envoy Gateway отправляет трейсы через OTLP/gRPC в
OpenTelemetry Collector; трейсы формируются на входном слое.

## Хранилище

Трейсы лежат на PVC `tempo-data` (Longhorn, `longhorn-retain`) в `/var/tempo`:
`wal` — незакрытые блоки, `blocks` — скомпактированные. Retention задан в
`backend_scheduler.provider.compaction.compaction.block_retention` и удаляет
устаревшие блоки; размер тома — в манифесте PVC, расширение на месте — в
`RUNBOOK.md`.

В production Tempo принято хранить трейсы в S3-совместимом объектном хранилище
(у homelab для этого есть RustFS): это позволяет переживать потерю узла и не
ограничиваться локальным диском. Переезд на S3 — отдельная задача.

Проверка — в `RUNBOOK.md`.
