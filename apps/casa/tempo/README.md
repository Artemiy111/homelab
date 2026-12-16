# Tempo

Хранилище трейсов. Принимает OTLP от `otel-collector` и отдаёт трейсы Grafana.
Namespace `monitoring`.

```
Envoy Gateway ──OTLP/gRPC:4317──> otel-collector ──OTLP/gRPC:4317──> tempo <── Grafana
```

Приложения отдают трейсы в `otel-collector`; отдельный приёмник Tempo наружу не
публикуется.

Трейсы — PVC `tempo-data` на Longhorn (`longhorn-retain`), `/var/tempo`:
`wal` — незакрытые блоки, `blocks` — скомпактированные. Retention —
`backend_scheduler.provider.compaction.compaction.block_retention`; размер тома —
в манифесте, расширение на месте — в `RUNBOOK.md`.

Для production принято хранить трейсы в S3 (есть RustFS): это переживает потерю
узла. Переезд — отдельная задача.

## Алёрты

`VMRule` в `manifests/vmrules.yaml` — «Трейсы не поступают в Tempo»
(`source="vmalert"`).
