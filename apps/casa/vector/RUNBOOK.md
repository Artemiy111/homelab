# Vector

## Проверить, что пайплайн работает

```sh
kubectl -n monitoring-system get ds,pod -l app=vector
kubectl -n monitoring-system exec ds/vector -- vector validate /etc/vector/vector.yaml
kubectl -n monitoring-system port-forward svc/vector 8686:8686
curl -s http://127.0.0.1:8686/health
curl -s http://127.0.0.1:9598/metrics | grep vector_component_sent_events_total
```

Ожидаем: под `Ready`, `vector validate` печатает `Validated`, `/health` отвечает
`OK`, у компонентов `pods` и `strip_ansi` растёт
`vector_component_sent_events_total`.

## Посмотреть живой поток событий

Порт-форвард API из предыдущего раздела, затем в другом терминале:

```sh
vector tap --url http://127.0.0.1:8686 -q --duration-ms 5000 'strip_ansi'
```

`-q` печатает только события, без служебных полей; `-m` добавляет id компонента.
Вместо `strip_ansi` можно смотреть вход любого компонента, например `pods`.

Если событий нет, проверить, что на ноде вообще пишутся логи:
`kubectl -n monitoring-system logs ds/vector` и
`kubectl -n monitoring-system exec ds/vector -- ls /var/log/pods | head`.

## Посмотреть топологию и throughput

```sh
vector top --url http://127.0.0.1:8686
```

В TUI видно события/с и ошибки по каждому компоненту; `q` — выход.

## Проверить конфиг и VRL локально

```sh
VECTOR_SELF_NODE_NAME=test vector validate --no-environment \
  apps/casa/vector/manifests/config/vector.yaml

vector vrl -i events.json '.message = strip_ansi_escape_codes(string!(.message))'
```

`events.json` — по одному JSON-событию на строку. Для проверки VRL на реальном
событии его можно взять из вывода `vector tap` и подать в `vector vrl`.

## Известные сбои

- **Событий нет (`component_id="pods"` в метрике `vector_component_sent_events_total`
  равен 0), ошибок в логах пода нет** — Vector не читает `/var/log/pods`.
  Проверить: `kubectl -n monitoring-system exec ds/vector -- ls /var/log/pods`.
  `Permission denied` означает, что под снова не root или включён `hostUsers: false`
  (UID 10001 из user namespace не владелец каталога `root:root 750`). Рабочая
  конфигурация — `runAsUser: 0` и `hostUsers: true`; не менять без замены
  источника на API-чтение.
- **`vector tap` не подключается** — проверить, что API включён в конфиге и
  порт-форвард жив: `curl -s http://127.0.0.1:8686/health`.
