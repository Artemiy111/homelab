# vmalert

Компонент VictoriaMetrics, который оценивает PromQL отдельно от Grafana. Правила
живут в `VMRule`, процесс читает их по селектору, опрашивает VictoriaMetrics и
шлёт алерты в Alertmanager. UI и своей базы нет.

Кроме алертов vmalert считает recording rules: результат правила уходит обратно
в VictoriaMetrics через `remoteWrite` и дальше читается как обычная серия.

## Зачем

13 правил перенесены из `GrafanaAlertRuleGroup` с сохранением выражения, `for`,
`severity` и аннотаций. Лейбл `source="vmalert"` отличает их от копий Grafana
(`source="grafana"`); inhibit-правило глушит копию, поэтому дубликата в ntfy нет.

LogQL-правило из `alerts-logs.yaml` осталось в Grafana: vmalert умеет только
PromQL. Пока старые правила не удалены, определения есть в двух местах — цена
сравнения движков.

## Размещение правил

`VMRule` лежит в манифестах приложения-владельца и в его namespace; все они
несут лейбл `monitoring: enabled`, а VMAlert выбирает их во всех namespace
(`ruleNamespaceSelector: {}`) — так же, как vmagent выбирает scrape-объекты.
Сертификаты — `platform/casa/cert-manager`, логи и серии Loki — `apps/casa/loki`,
ФС узла — `apps/casa/node-exporter` (`monitoring-system`), трейсы Tempo —
`apps/casa/tempo`, VictoriaMetrics/vmagent/PVC — `apps/casa/victoria-metrics`,
Vault — `platform/casa/vault` (без дубля в Grafana). В каталоге vmalert остался
только recording rule.

## Отличия при переносе

- цепочка `A → reduce → threshold` стала одним PromQL;
- где редьюсер был `max`, добавлена обёртка `max(...) > 0`;
- `{{ $values.A }}` заменён на `{{ $value }}`: в Alertmanager нет `$values`.

## Recording rules

Правило `node_namespace_pod_container:container_cpu_usage_seconds_total:sum_irate`
перенесено из группы `k8s.rules.container_cpu_usage_seconds_total` kube-prometheus
и нужно панелям CPU в дашборде CloudNativePG: это не метрика экспортёра, а
результат вычисления. Правило совпадает с upstream посимвольно: `cluster` в
`by` и в джойне работает, потому что лейбл `cluster` добавлен внешним — его
ставят `VMAgent` и `VMAlert` в `externalLabels`.

`remoteWrite.url` указывается базой (`http://...:8428`), потому что vmalert
дописывает `/api/v1/write` сам; в `VMAgent` тот же URL, наоборот, используется
как есть. С неверным путём vmalert не падает: он пишет 400 в лог и дропает
серии, поэтому проверять надо появлением серии в VictoriaMetrics.

## Метрики

`vmscrapeservice.yaml` скрейпит сам vmalert (`/metrics`, порт `http`) — на этих
метриках живёт дашборд `victoriametrics-vmalert`: сколько правил в группе,
когда был последний успешный обход, сколько ошибок. Без скрейпа дашборд пустой,
хотя правила работают.

## Ограничения

Нельзя перенести LogQL и не-PromQL источники. Состояние между рестартами не
сохраняется, но оно не нужно: активные алерты и тишины хранит Alertmanager.
Инстанс один, без HA.
