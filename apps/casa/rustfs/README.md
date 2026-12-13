# RustFS — S3-совместимое объектное хранилище

RustFS — объектное хранилище с полным S3 API (аналог MinIO на Rust). Режим
single-node single-disk: без erasure coding и избыточности. Отказ диска = отказ
хранилища; бэкапы решаются отдельно.

S3 API — `https://s3.${DOMAIN}`, консоль — `https://rustfs.${DOMAIN}` (редирект
на `/rustfs/console/`). `RUSTFS_SERVER_DOMAINS` намеренно не задан: с ним ломается
аутентификация консоли (rustfs#887). Оба маршрута идут через Envoy Gateway.

Браузерная консоль считает S3-endpoint'ом собственный хост и шлёт подписанные
SigV4-запросы на `rustfs.${DOMAIN}`. Поэтому Envoy Gateway направляет на порт 80
запросы с `Authorization: AWS4-HMAC-SHA256`, путь `/rustfs/console/*` — на порт
9001, а корень редиректит на UI. Без этих роутеров вход ломается
(`SignatureDoesNotMatch`, rustfs#887, rustfs#3062).

Root-креды хранилища — в Vault (`kv/rustfs/credentials`): `RUSTFS_ACCESS_KEY`,
`RUSTFS_SECRET_KEY`; ими же входят в консоль. Образ работает под uid/gid
`1000:1000`, чтобы писать в том без chown под root.

## Зеркало артефактов для CI

Бакет `mirror` — заранее скачанные бинарники и архивы, которые CI тянет
анонимно по HTTP, не ходя в интернет:

```text
http://rustfs.rustfs.svc.cluster.local/mirror/<path>
```

Анонимность даёт policy бакета (`infra/casa/terraform/rustfs`): отдельного
пользователя только на чтение RustFS не отдаёт (IAM API нет, есть только root).
Policy пускает анонимные `GET` и изнутри кластера, и через Envoy Gateway, поэтому
публичный путь `https://s3.<домен>/mirror/<path>` работает, но контрактом не
является; закрыть его снятием policy нельзя — вместе с ним выключится и
внутрикластерный адрес (#732).

Потребители зеркала: CI homelab (схемы kubeconform, Terraform с провайдерами),
CI `cert-manager-webhook-dns01` (Go, Helm) и CI `kubiform` (Go). Модули Go идут
напрямую через `proxy.golang.org`: `GOPROXY` в пайплайнах не задан.

Правило без `matches` должно оставаться **последним**: Gateway API отдаёт
приоритет более специфичным правилам, а безусловное забирает анонимное чтение
зеркала и подписанные POST на `/`. Потеря правила уже случалась (#728,
`docs/incidents/0007`) и выглядит как 404 на существующем объекте.

Что зеркалировать — `artifacts.tsv` (`<path> <sha256> <url>`). Скачивает и
складывает CronJob `mirror-sync`; схемы kubeconform он же собирает из git.
Артефакты с известным sha256 проверяются перед загрузкой, CI — после скачивания.
Бакет append-only: чтобы заменить версию, удалить объект и перезапустить.
Схемы CR лежат одним архивом `datreeio/CRDs-catalog` на закреплённую ревизию;
порядок обновления — в `RUNBOOK.md`. Бинарники гейтов с релизом на GitHub отдаёт
raw-прокси OpenArtifact; в зеркале остаются схемы Kubernetes, Terraform с
провайдерами, Go и Helm.

Бакет описан в Terraform: правка в консоли будет перезаписана на следующем
`terraform apply`. Скрипт и `artifacts.tsv` едут в ConfigMap через kustomize.

### Образ mirror-sync

Свой образ (`mirror-sync-image/Dockerfile`) на базе `amazon/aws-cli` с заранее
поставленными `git tar gzip`: `git` тянет схемы CRD по SHA и перечисляет
`.terraform.lock.hcl` по веткам, `tar` с `gzip` собирают архивы. `dnf install` в
рантайме стоил 25–30 с и сотни МиБ RSS на каждом прогоне, поэтому пакеты
ставятся на сборке.

Собирает `.forgejo/workflows/130-mirror-sync-image.yml`, пушит
`forgejo.biplane.casa/artemiy/rustfs-mirror-sync`; Renovate отслеживает тег и
digest. Парного workflow в `.github/workflows` нет: реестр живёт только на
стенде. Доступ из job'ов CI даёт NetworkPolicy `allow-ingress` (namespace
`forgejo`, порт 9000).

## Зеркало Terraform-провайдеров

Без пакетов провайдеров `terraform init` в CI не проходит. Список версий берётся
из `.terraform.lock.hcl` в git — расхождение с ним означает, что зеркало
разошлось с кодом.

Скачивает тот же `mirror-sync` через egress-прокси 3x-ui: `registry.terraform.io`
режет запросы из этой сети. Целостность двухслойная: sha256 архива сверяется с
ответом реестра и с `zh:`-хэшами lock-файла.

Раскладка повторяет `filesystem_mirror`:

```text
mirror/providers/registry.terraform.io/<namespace>/<type>/terraform-provider-<type>_<version>_linux_amd64.zip
```

Файловый mirror, а не `network_mirror`: последний требует HTTPS, а зеркало
отдаётся по HTTP внутри кластера. CI собирает каталог из объектов бакета и
указывает его в `.terraformrc`, исключая `direct`.

Версии синхронизируются по всем веткам: реноватные ветки меняют lock-файл, и без
них гейт на таком PR не проходит. Lock-файлы ищутся во всём дереве
(`infra/casa`, `infra/global`): пропущенный рут — отсутствующий в зеркале пакет.
CI ждёт архив до десяти минут. Синхронизация читает ветки токеном Renovate; для
зеркала стоит завести отдельную учётку с правом только на чтение.

## Вход в консоль

Консоль после входа ходит в API по `/rustfs/admin/v3`, URL зашит в её JS.
Префикс `/rustfs/admin` — API, `/rustfs/console` — статика. Редирект с `/` задан
**только для GET**: подписанный SigV4 POST попадает в редирект, получает `308`,
и подпись перестаёт сходиться (`Signature is required`), хотя креды валидны.

Правило по заголовку `Authorization` не спасает подписанный запрос на `/`:
`Exact`-путь `/` специфичнее match по заголовку, поэтому редирект выигрывает.
`POST` и `HEAD` проваливаются в catch-all и уходят в S3 API.

`kubectl port-forward deploy/rustfs 9001:9001` работает, потому что обходит Envoy
Gateway. Апстрим знает о проблеме (rustfs#2433), но закрыл как `question`.

## Ограничения

- Single-node single-disk: нет репликации и erasure coding.
- Хранилище не в бэкапах платформы: для больших объёмов нужна S3-репликация или
  `rclone sync` на внешнее хранилище.

Эксплуатация — в `RUNBOOK.md`.
