# GitLab CE (тестовый стенд)

GitLab CE одним подом из `gitlab/gitlab-ce` — для проверки, не для
эксплуатации. Внутри nginx, puma, sidekiq, Gitaly и встроенные PostgreSQL с
Redis. URL: `https://gitlab.example.com/`.

Один под — это single point of failure, простой при обновлении и нет
масштабирования. Для теста приемлемо: чарт `gitlab/gitlab` требует десяток подов
и ~10 Gi RAM, на текущем узле не влезет.

## Конфигурация

Весь `gitlab.rb` лежит в ConfigMap `gitlab-omnibus` и передаётся через
`GITLAB_OMNIBUS_CONFIG`; `/etc/gitlab` остаётся чистым PVC под секреты и host
keys.

| Параметр | Зачем |
|---|---|
| `external_url` https, nginx на HTTP :80 | иначе Envoy Gateway → GitLab → Envoy Gateway даёт цикл редиректов |
| `trusted_proxies` | pod CIDR k0s, чтобы Rails верил `X-Forwarded-Proto` |
| `prometheus_monitoring` off | снимает Prometheus, Grafana, Alertmanager и экспортеры (~1 Gi) |
| `gitlab_kas`, `gitlab_pages`, `registry`, `mattermost` off | тестовому инстансу не нужны |
| `puma['worker_processes'] = 0`, `sidekiq['max_concurrency'] = 5`, `postgresql['shared_buffers'] = "256MB"` | omnibus сайзит по хосту (16 CPU, 27 Gi), а не по лимитам пода |

`DOMAIN` и `TZ` приходят из ConfigMap `gitlab` в namespace `gitlab`.

## Ограничения

- Нет SMTP: приглашения и уведомления не уходят.
- Нет Runner: пайплайны настроить можно, исполнять некому.
- Git по SSH не выставлен: только HTTP. Добавляется Service `2222:22` и
  `gitlab_shell_ssh_port`.
- NetworkPolicy нет: риск, что default-deny заблокирует http-пробы kubelet с IP
  узла.
- Резервных копий нет.

Вход, проверка и удаление — в `RUNBOOK.md`.

## Выключена

`deployment.yaml` держит `replicas: 0`: GitLab CE на одном узле занимает до
5Gi памяти, а узел уже заполнен (issue #727). Application синхронизирован, в
`kubectl -n gitlab get deploy` видно `READY 0/0` — выключенное состояние не
выглядит как расхождение с git.

Включение и выключение — в `RUNBOOK.md`.
