# Grafana Alloy

Агент сбора логов. DaemonSet тянет логи подов своей ноды через API и пушит в
Loki. Выбран вместо Promtail (EOL) и Filebeat/ELK (выведен из эксплуатации).

```
API сервера ──(pods/log)──> alloy ──push──> loki:3100
```

`loki.source.kubernetes` читает `pods/log`, а не файлы `/var/log/pods`: без root,
privileged и hostPath, метаданные пода приходят штатно. `discovery.kubernetes`
фильтрует по `spec.nodeName`, иначе DaemonSet дублировал бы логи кластера.

## Сбор

`discovery.kubernetes` (pod, фильтр по ноде) → `discovery.relabel`
(`namespace`/`pod`/`container`/`node`/`job`) → `loki.source.kubernetes` →
`loki.process "pods"` → `loki.write` в `loki.monitoring.svc:3100`. Логи узла —
`loki.source.journal` → `loki.process "journal"` → `loki.write`.

`loki.process` сначала убирает ANSI-последовательности и редактирует секреты
(значения после password/token/…, Bearer, JWT), затем разбирает строки:
`level`/`trace_id`/`span_id`, `logger` и поля Gatus/klog уходят в structured
metadata. Для журнала — decolorize, редакция секретов и `trace_id`/`span_id` в
structured metadata; `level`, `unit` и `node` приходят лейблами из
`loki.relabel "journal"` (`level` — из числового PRIORITY journald, `node` — из
`NODE_NAME`).

## Уровни логов

Поле `level` в structured metadata приводится к каноническому набору
`trace | debug | info | warn | error | fatal`. Регистр опускается, синонимы
сворачиваются: `warning` → `warn`, `err` → `error`, `crit`/`critical`/`emerg`/
`alert`/`panic`/`dpanic`/`ftl` → `fatal`, `notice`/`note`/`informational` → `info`.
Нераспознанные значения не попадают в `level`.

Источники уровня:

- JSON: `level`, `severity`, `severity_text`, `lvl`, `levelname`, `level_name`,
  `log_level`, `log.level`, `@level`; числовые уровни pino `10/20/30/40/50/60`
  → `trace/debug/info/warn/error/fatal`. `trace_id`/`span_id` берутся также из
  вариантов написания (`traceId`, `TraceID`, `trace.id`), `extra.*` и
  `span.id`; `logger` — из `logger`/`component`/`module`/`log.logger`/`@module`.
- logfmt: `level`, `severity`, `severity_text`, `lvl`, `levelname`,
  `level_name`, `log_level`, `@level`, `traceId`/`traceID` и аналоги span;
  `logger` — из `logger`/`component`/`module`.
- plain text: Gitea/Forgejo `[I]`, Jellyfin `[INF]`, Python `[INFO]`,
  Home Assistant/logrus `timestamp LEVEL` и `timestamp [LEVEL]`, Ruby/Rails/
  Sidekiq `I, [...]`, 3x-ui `INFO - ...` и `INFO timestamp`, MariaDB `[Note]`,
  Redis/Valkey-маркеры `#`→`warn`, `*`→`info`, `-`/`.`→`debug`, Falco
  `Notice`, PHP `[php:warn]`.
- klog: первая буква `I`/`W`/`E`/`F` → `info`/`warn`/`error`/`fatal`, кроме неё
  в metadata остаётся `klog_level`.
- journald: PRIORITY `0–2` → `fatal`, `3` → `error`, `4` → `warn`, `5–6` →
  `info`, `7` → `debug`.

Строки без уровня поля `level` не получают; access-логи envoy/nginx/oauth2-proxy/
element-web и прочие сообщения без severity остаются без него.

Запросы Loki и алерты фильтруют по каноническим значениям без `(?i)`:
ошибки — `level=~"error|fatal"`, предупреждения и ошибки —
`level=~"warn|error|fatal"`.

- имя ноды — через Downward API; контейнер non-root;
- journald: hostPath `/var/log/journal`, `/run/log/journal`, `/etc/machine-id`,
  `supplementalGroups: [190]`;
- RBAC: `pods`/`namespaces`/`nodes` list/watch, `pods/log` get;
- под, Service и RBAC — в `monitoring-system` (`privileged` из-за hostPath
  журналов);
- push в Loki разрешает правило для `monitoring-system`/`app: alloy` на порт
  3100 в NetworkPolicy `allow-ingress` ns `monitoring`.
