# RUNBOOK: OpenArtifact

Домен: `https://openartifact.biplane.casa`. Namespace: `openartifact`.

## Первый вход

Пароль первого админа лежит в Vault по пути `kv/openartifact/bootstrap`
(ключ `admin-password`) и попадает в Secret `openartifact-bootstrap`. Войти под
пользователем `admin`; OpenArtifact при первом входе попросит сменить пароль.

Первый админ создаётся только на **пустой** базе: если bootstrap не сработал,
проверять, что база ещё не имеет пользователей.

## Создать первый репозиторий

В UI: `Repositories → New repository`, выбрать формат и тип (hosted / proxy /
group). Для proxy указать upstream-URL. Клиентские команды для каждого формата
UI показывает на странице репозитория.

Действующий список репозиториев — в UI (`Repositories`); назначение каждого —
в README юнита.

## Проверка npm-прокси

Прокси должен отдавать packument анонимно — снаружи и из кластера:

```sh
curl -sk --resolve openartifact.biplane.casa:443:<node1-ip> \
  -o /dev/null -sS -w "%{http_code}\n" \
  https://openartifact.biplane.casa/repos/npm-proxy/lodash
```

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n forgejo run curl --rm -i \
  --restart=Never --image=curlimages/curl -- \
  -s -o /dev/null -w "%{http_code}\n" \
  http://openartifact.openartifact.svc.cluster.local:8080/repos/npm-proxy/lodash
```

Ожидаемо `200` в обоих случаях. `403` из кластера при работающем внешнем
проверке — NetworkPolicy: ns `forgejo`/`forgejo-runners` должны быть в
`allow-ingress` (`apps/casa/openartifact/manifests/networkpolicy.yaml`).

## Обновление

Версия чарта зафиксирована в `clusters/casa/argocd/apps/openartifact.yaml`
(`targetRevision`). Обновление приезжает PR от Renovate; после merge Argo
синхронизирует, миграции применяются при старте (advisory-lock в PostgreSQL).

Проверка после обновления:

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n openartifact rollout status deploy/openartifact
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n openartifact logs deploy/openartifact --since=5m
```

Ожидаемо: миграции прошли, нет строк `error`. Перед мажорными апгрейдами —
запустить бэкап (ниже).

## Сканеры Trivy и Grype

Состояние сканеров видно в логах старта пода:

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n openartifact logs deploy/openartifact | grep -i "scanner"
```

Ожидаемо для каждого из Trivy и Grype строка `vulnerability scanner
available` с полями `binary` (путь к автоустановленному бинарю в кэше),
`cache_dir` и `db_state`. Сразу после рестарта `db_state` показывает загрузку
базы — базы суммарно занимают гигабайты, первая загрузка небыстрая.

Сканирование запускается из UI на странице пакета (вкладка сканирования) или
через REST API. Проба на реальном пакете из `npm-proxy` показывает найденные
уязвимости и версию базы, с которой они найдены.

Диагностика:

- `scanner_install_noexec` — том кэша смонтирован с `noexec`: проверять
  storageClass тома `openartifact-scanners`.
- `scanner_db_unavailable` дольше получаса — скачивание БД падает: смотреть
  полные логи пода вокруг строк `scanner`; egress не ограничен, так что
  обычно проблема на стороне upstream-источника БД.
- База «протухла» после долгого простоя кластера — фон обновит её сам по
  интервалу из чарта; форсировать можно рестартом пода.

## Бэкап

Бэкапы пишутся в отдельный том (path `/var/lib/openartifact/backups`).
Запускается из UI (`Administration → Backup`) или CLI `oa backup` внутри пода:

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n openartifact exec deploy/openartifact -- oa backup
```

Процедура восстановления из бэкапа **не проверена** на этом стенде: перед
полаганием на неё выполнить упражнение (поднять временную базу и пустой том,
развернуть бэкап, сверить содержимое). Том артефактов и том бэкапов — два
разных PVC: бэкап переживает потерю основного тома, но живёт в том же
кластере.

## Сброс пароля admin

Утилита `oa resetpw` в образе есть. Выполнять с подключённой базой и тем же
`OPENARTIFACT_SECRET_KEY` (секреты берутся из существующих Secret'ов):

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n openartifact exec -it deploy/openartifact -- oa resetpw admin
```

Процедура не проверена на стенде; если `resetpw` откажется работать в контейнере
с read-only rootfs, выполнять из временного пода с тем же образом и
`envFrom openartifact-secrets`.

## Диагностика

- Под не стартует, `CrashLoopBackOff`: смотреть `kubectl logs` и состояние
  Secret'ов (`openartifact-db-auth`, `openartifact-secrets`,
  `openartifact-bootstrap`). Если Secret'ы пустые — значения не заведены в
  Vault или VSO не отреконсилировал.
- «Connection refused» к базе: кластер `shared` в `databases`; проверить
  NetworkPolicy `allow-shared-from-consumers` — namespace `openartifact`
  должен быть в списке потребителей.
- HTTP-проверка с macOS:

```sh
curl -sk --resolve openartifact.biplane.casa:443:<node1-ip> \
  -o /dev/null -sS -w "%{http_code}\n" https://openartifact.biplane.casa/
```

Ожидаемо `200` (страница входа). Метрики:

```sh
KUBECONFIG=~/.kube/configs/homelab.yaml kubectl -n openartifact run curl --rm -i --restart=Never --image=curlimages/curl -- -s http://openartifact:8080/metrics | head -5
```

Ожидаемо строки `# HELP`/`# TYPE` OpenArtifact-метрик.
