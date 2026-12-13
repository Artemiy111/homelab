# Beyla

eBPF-автоинструментация: трейсы и RED-метрики сервисов namespace `element`
(Synapse, LiveKit, coturn, lk-jwt) без изменений в приложениях. Ни один из них
не умеет отдавать трейсы сам.

Трейсы ingress сохраняются: Envoy пропагирует `traceparent`, а сэмплер
`parentbased_traceidratio` уважает решение родителя.

| Компонент | Трейсы | Замечание |
|---|---|---|
| LiveKit (Go) | да | first-class, плюс `application_runtime` |
| lk-jwt-service (Go) | да | то же |
| Synapse (Python) | HTTP-уровень | без бизнес-спанов |
| coturn (C) | HTTP-уровень | то же |

## Выключена

DaemonSet планируется только на узлы с лейблом `homelab.io/beyla=enabled`, а
таких нет. Application синхронизирован, в `kubectl get ds` видно `DESIRED 0` —
выключенное состояние не выглядит как расхождение с git. Причина — стоимость
eBPF-агента на одном узле; трейсы Element идут через `otel-collector`.

Включение и выключение — в `RUNBOOK.md`.

## Ограничения

- `hostPID: true` — единственное lint-исключение.
- Не заменяет OTel SDK: спаны на уровне HTTP-транзакции, без внутренних вызовов.
- `monitoring` исключён через `default_exclude_instrument`.
- Объём проб зависит от числа процессов; сейчас один namespace через
  `discovery.instrument`.
