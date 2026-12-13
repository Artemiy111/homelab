# Forgejo

Forgejo — лёгкая self-hosted Git-платформа (форк Gitea), основной дом этого
репозитория. URL — `https://forgejo.example.com/`, Git over SSH —
`ssh://git@forgejo.example.com:2222/OWNER/REPO.git`. Самостоятельная регистрация
выключена, новые репозитории и профили приватны.

Домен, `service.ssh.externalIPs` и discovery URL Zitadel заданы в `valuesObject`
(`docs/adr/0009`). Credentials приходят из Vault, в Application лежат ссылки
`existingSecret`.

## Как развёрнуто

Официального чарта нет; используется **forgejo-helm** из `forgejo-contrib` на
Codeberg (форк чарта Gitea: внешняя база, rootless-образ, admin и метрики).

Две особенности чарта:

- **`appVersion` в git-дереве неверный.** В `Chart.yaml` на теге `v16.0.1`
  лежит `appVersion: 14.0.1`; настоящий подставляется только в OCI-артефакт при
  релизе. Поэтому `image.tag` и `image.digest` заданы явно, иначе Argo
  развернул бы Forgejo 14.
- **Веб-мастера установки нет.** Чарт ставит `INSTALL_LOCK=true`, конфигурация
  приезжает из values, админ создаётся init-контейнером.

## Actions и runner

Forgejo Actions — CI/CD из `.forgejo/workflows/`. Сервер планирует задачи и
хранит логи с артефактами; исполняет их **Forgejo Runner** в namespace
`forgejo-runners` с лейблами `privileged` (DinD). Сам Forgejo живёт в `forgejo`
под `restricted`.

В поде два контейнера: `runner` и `dind` (`docker:dind`). Они делят сетевой
namespace: раннер ходит к dockerd по `tcp://127.0.0.1:2375`, job-контейнеры
внутри dind — по имени `dind` (`--add-host=dind:host-gateway`). Job'ы получают
Docker, но не демон узла. Том dind — `local-path`, а не Longhorn: кэш образов
можно потерять, а Longhorn остаётся под важными данными. `local-path` не
enforce'ит квоту, предел задаёт очистка (`docker system prune`).

**Конкурентность workflow.** По умолчанию Forgejo отменяет предыдущий прогон
того же workflow при `push` или `pull_request (synchronize)`. Там, где важен
результат каждого коммита, задаётся `concurrency: { cancel-in-progress: false }`
— без `group` Forgejo перестаёт управлять конкурентностью. Это поведение
именно Forgejo, а не GitHub: у GitHub отмена существует только внутри группы,
поэтому в `.github/workflows/` блока нет ни в одном файле. Число одновременных
job'ов ограничивает `runner.capacity`; лимиты ресурсов — там же, в
`container.options` (`--cpus`/`--memory`), потому что job'ы создаёт внутренний
dockerd.

**Очередь и имена файлов.** При `capacity: 4` порядок ожидания задаёт имя файла
workflow: Forgejo обходит каталог по алфавиту и выдаёт номера, раннер забирает
их по возрастанию. Поэтому тяжёлые гейты названы так, чтобы попадать в первую
волну (`010-ansible.yml`, `020-trivy.yml`, `030-kubeconform.yml`), номера с
шагом 10. Переименование меняет только `workflow_id` в API; имя проверки в PR
собирается из `name:` и имени джоба.

**Метки** (`runs-on`) и образы заданы в ConfigMap'е. `ubuntu-latest` и
`ubuntu-24.04` указывают на `ghcr.io/catthehacker/ubuntu:act-24.04`,
`ubuntu-22.04` — на `act-22.04` для отката. Ссылка несёт тег и дайджест:
резолвится дайджест, тег называет версию. `act-*` — slim-сборка с git, docker
CLI, python и node; `full-*` не нужна. Голый `node:lts` не подходит: в нём нет
docker CLI. Смена дайджеста действует только после перезапуска пода раннера —
конфиг читается при старте.

**Кэш образов.** Job-образы идут через OCI-прокси OpenArtifact
(`openartifact.biplane.casa/oci-proxy`): `catthehacker/ubuntu` из GHCR,
`library/docker` из Docker Hub. HTTPS, анонимное чтение, дайджесты upstream
сохраняются.

Раннер — это RCE по определению. Область instance-wide: workflow любого
репозитория может запускать job'ы; при внешних контрибьюторах раннер надо сузить
или вынести на отдельную ВМ. Кэш держит раннер (`emptyDir`), логи и артефакты —
Forgejo. Том dind растёт от образов — очистка в `RUNBOOK.md`.

### Зеркало экшенов

Раннер забирает `uses: actions/...` **с локального инстанса**, а не с
`data.forgejo.org`: тот периодически недоступен, и job падает до старта шагов.
Источник задаёт `actions.DEFAULT_ACTIONS_URL`. Настройка instance-wide: любой
`uses: <owner>/<repo>` без схемы разворачивается в `<URL>/<owner>/<repo>`,
поэтому под локальным инстансом должен быть весь используемый набор. В
организации `actions` зазеркалены все репозитории из `data.forgejo.org/actions`
(плюс `setup-java`), все public для анонимного клона; native mirror'ы
обновляются сами. Сторонние экшены тоже пойдут на локальный инстанс.

Исключение — `actions/cache`: это репозиторий с **реальной историей** апстрима,
долитой вручную. Миграцию mirror'а Forgejo валит на объекте со сверхдлинным
путём (`largePathname`) в старой истории `cache`, поэтому историю затягивает
обычный `git fetch` внутри пода — он fsck не включает. Снапшот одного коммита
теряет теги и SHA выше `v4`, а экшены вроде `setup-trivy` пинят `actions/cache`
по SHA. Обновление — вручную, тем же `git fetch`; команды в `RUNBOOK.md`.

### Релизы и пакеты

**Релизы** работают с автоматическим токеном workflow (write на репозиторий,
кроме `pull_request` из форка). `actions/forgejo-release@v2` создаёт тег, draft-
релиз и заливает файлы из `release-dir`. Draft публикуется отдельным шагом через
`PATCH /repos/{owner}/{repo}/releases/{id}`:

```yaml
- uses: actions/forgejo-release@v2
  with:
    direction: upload
    tag: ${{ github.ref_name }}
    token: ${{ github.token }}
```

**Пакеты** требуют отдельного токена: автоматический не даёт write на пакеты, и
`docker push` / `PUT /api/packages/...` возвращают `401`. Нужен personal access
token со scope `write:package` (+ `read:repository`) в секрете репозитория.

- реестр контейнеров — публичный хост Forgejo; внутренний
  `http://forgejo-http.forgejo.svc.cluster.local` не годится, там нет TLS;
- реестр пакетов живёт под `/api/packages/{owner}/...`, не `/api/v1`;
- generic-пакеты: `PUT /api/packages/{owner}/generic/{package}/{version}/{file}`;
- пакет не привязывается к репозиторию сам: URL push'а содержит только владельца.
  Привязка — `POST /api/v1/packages/{owner}/{type}/{name}/-/link/{repo}` или
  вручную в настройках версии. Для повторных версий привязка сохраняется.

## Обновления зависимостей

Renovate запускается заданием по расписанию в этом namespace, ходит в Forgejo
под отдельной учёткой бота и открывает PR из `renovate/*`. Перечень найденного
живёт в issue `Dependency Dashboard`.

Почему здесь, а не в job'ах раннера: Renovate обращается наружу (github.com,
реестры образов, registry.terraform.io), а job'ы идут через кэш и до части
хостов не дотягиваются.

Учётка бота отдельная: PR и коммиты подписаны ботом, отзыв токена не задевает
личные доступы. Подпись задана явно (`RENOVATE_GIT_AUTHOR`), потому что уезжает
в публичное зеркало. Политика — в `renovate.json`.

Токен github.com нужен, потому что анонимный лимит — 60 запросов в час на IP.
Он лежит в `kv/github/`, достаточен read (ADR 0006).

**Наружу — через прокси 3x-ui.** Часть апстримов режет запросы из этой сети:
реестр HashiCorp отвечает `x-amzn-waf-reason: geo`, а `releases.hashicorp.com` и
`registry.opentofu.org` — тем же. Через HTTP-прокси `xui-egress` находятся все
восемь. Учётка своя на каждого потребителя. Внутренние адреса и реестр Yandex
Cloud идут мимо прокси: из-за зарубежного выхода запрос к нему висит до
таймаута.

**Чего Renovate не умеет.** Версия bun зашита в `artifacts.tsv` (зеркало в
RustFS), `tools.tsv` devcontainer'а и `bun-download-url` workflow. Renovate видит
только последнее, и такой PR ломает CI: скачивается старая версия из зеркала.
Обновление выключено в `renovate.json`, версия поднимается руками синхронно во
всех местах. Так же руками — версии в `artifacts.tsv` и `tools.tsv`.

**Кэш переживает прогон.** Метаданные реестров и инструменты лежат в `cacheDir`
на Longhorn, а не в `emptyDir`: иначе каждый запуск заново тянет всё через
прокси. Том без `retain` — кэш восстановим.

**Частный реестр.** Образ `structurizr` в Yandex Cloud Registry; без кредов
Renovate не получает digest (`Could not determine new digest for update`). Ключ
подставляется в env, из которых Renovate собирает `hostRules`.

**Мажоры не приезжают PR'ом.** Новая мажорная версия ждёт подтверждения в
дашборде: мажор здесь чаще платформа или хранилище данных, и решение отдельное.

**Очередь обновлений.** Число одновременных PR ограничено (`prConcurrentLimit`);
предложения сверх него ждут в `Rate-Limited`. Почасового лимита нет
(`prHourlyLimit: 0`) — он сдерживал только первый прогон.

**Теги в манифестах.** У менеджера `kubernetes` нет шаблонов по умолчанию.
Шаблон задан на `apps/casa/**/manifests/` и `platform/casa/**/manifests/`.
Образы в ConfigMap (метки `runs-on` раннера) Renovate не видит — их обновляют
руками.

**Заголовки PR ограничены.** Тема PR становится темой squash-коммита с ` (#<n>)`,
а `commitlint` держит 70 символов. Поэтому в теме docker-зависимостей только имя
образа, для длинных имён задан короткий топик. Иначе PR не смержить.

## Хранилище

`persistence.claimName: forgejo-data`, класс `longhorn-retain`. Стратегия
`Recreate` (дефолт чарта): том RWO, два пода его не смонтируют. Имя PVC после
установки не меняется — это будет новый том.

В томе: `git/repositories`, LFS-объекты, вложения, аватары, `custom/` и
сгенерированный `app.ini`. **База — не здесь**, она в CNPG. Для полного
восстановления нужны обе половины.

## База

Кластер `shared` (namespace `databases`), роль и база `forgejo`. Подключение —
`shared-rw.databases.svc.cluster.local:5432`, доступ разрешён в
`platform/casa/cnpg/manifests/networkpolicy.yaml`. Пароль из `kv/forgejo/db`
подставляется в app.ini через `FORGEJO__database__PASSWD`; секрет чарту не
нужен.

## Merge-сообщения

Тело merge/squash-коммита задаёт серверный шаблон
`{CustomPath}/default_merge_message/SQUASH_TEMPLATE.md` (`CustomPath` —
`/data/gitea`, не `/data/git`). Файл приезжает из ConfigMap
`forgejo-merge-message` и делает тело пустым: без него Forgejo дописывает
`Reviewed-on: <url>`, а это внутренний домен в публичной истории (#25).

Шаблоны читаются один раз при старте, поэтому после правки ConfigMap нужен
рестарт. Per-repo вариант `.gitea/default_merge_message/` (в 16.0.2 путь
`.forgejo/` не читается) переопределяет шаблон только для одного репозитория.

`fj pr merge` шаблон не использует и добавляет `Reviewed-on:` сам, поэтому
мёржить нужно с `-m ""` (`docs/agents/commit-conventions.md`).

## Секреты

| Путь Vault | Ключи | Secret | Кто читает |
|---|---|---|---|
| `kv/forgejo/db` | `username`, `password` | `forgejo-db` | чарт (env → app.ini) |
| `kv/forgejo/@monitoring/forgejo-metrics-token` | `FORGEJO_METRICS_TOKEN` | `forgejo-metrics` | чарт (env → app.ini) |
| `kv/forgejo/@renovate/token` | `RENOVATE_TOKEN` | `forgejo-renovate` | CronJob `renovate` |
| `kv/github/api-token` | `RENOVATE_GITHUB_COM_TOKEN` | `forgejo-renovate-github` | CronJob `renovate` |
| `kv/3x-ui/@renovate/egress` | `username`, `password` | `forgejo-renovate-egress` | CronJob `renovate` (egress) |
| `kv/yc/cloud-registry` | `key` | `forgejo-renovate-yc` | CronJob `renovate` (частный реестр) |
| `kv/forgejo/admin` | `username`, `password` | `forgejo-admin` | чарт (init-контейнер) |
| `kv/forgejo/runner` | `token` | `forgejo-runner` | регистрация раннера |
| `kv/forgejo/oidc` | `key`, `secret` | `forgejo-oidc` | чарт (init-контейнер) |

Все девять — `VaultStaticSecret`, значения заводит человек.

**Админ — служебная учётка** (`forgejo-admin`, `admin@example.com`), не личный
аккаунт: у роли и человека разные пароли и последствия утечки. Логин `admin`
нельзя — Forgejo резервирует имя («name is reserved»).

Режим `initialOnlyNoReset`: пароль выставляется при создании пользователя и
больше не трогается. Чарт создаёт админа только если такого пользователя ещё
нет; на живом стенде его завели руками (`forgejo admin user create`).

Пользователи: `forgejo-admin` (служебный админ), `artemiy` (личный) и
`renovate-bot`.

Секреты сервиса названы с префиксом `forgejo-`: чарт создаёт Secret с именем
релиза (`forgejo`) для своих init-скриптов, а совпадение имён дало бы двух
владельцев одного объекта.

## Вход через Zitadel (OIDC)

Локальная форма входа остаётся включённой: страховка, если Zitadel недоступен
или сломан issuer, и доказательство права на привязку. Через OIDC ходят
`forgejo-admin` и `artemiy`; учётки привязываются к существующим.

Источник создаёт init-контейнер чарта: блок `gitea.oauth[]` превращается в
`forgejo admin auth add-oauth` или `update-oauth`. Значения живут в GitOps,
правка в UI затирается следующим sync.

| | |
|---|---|
| Имя источника | `zitadel` |
| Провайдер | `openidConnect`, auto discovery |
| Redirect URI | `https://forgejo.<домен>/user/oauth2/zitadel/callback` |
| Приложение в Zitadel | `infra/casa/terraform/zitadel` → `zitadel_application_v2.forgejo` |
| Client id/secret | `kv/forgejo/oidc` → Secret `forgejo-oidc` |
| Секция app.ini | `[oauth2_client]` |

Проверить источник — команда в `RUNBOOK.md`.

### Как привязываются учётки

Через OIDC **не создаётся ни одной учётки**: `ENABLE_AUTO_REGISTRATION: false`.
Незнакомый логин попадает на `/user/link_account` — форму локального входа.
Привязка происходит после ввода пароля существующей учётки; при 2FA Forgejo
запрашивает и его.

Дальше Forgejo помнит связь: `login_type=OAuth2`,
`login_source=<id источника>`, `login_name=<sub из Zitadel>`. По ней он находит
пользователя при каждом входе, не сверяясь по имени или почте. Привязка
переживает смену почты; отвязать можно в Settings → Linked accounts.

Порядок привязки — в `RUNBOOK.md`.

Почему не `ACCOUNT_LINKING: auto`: Forgejo ищет совпадение по имени, потом по
почте, и привязывает учётку молча, без пароля и 2FA. Для публичного
identity-провайдера контроль над почтой дал бы контроль над чужой учёткой.

### Грабли

- **Имя источника = сегмент колбэка.** Forgejo ищет источник по имени и
  подставляет его в `/user/oauth2/<имя>/callback`. Переименование без правки
  `name` в values и `redirect_uris` в Terraform ломает вход.
- **Ключи в Secret задаёт чарт:** `key` и `secret`, а не
  `OIDC_CLIENT_ID`/`OIDC_CLIENT_SECRET`, как у соседних приложений.
- **Имя `admin` зарезервировано** — логин Zitadel `admin` не получит учётку, пока
  автосоздание выключено, и не привяжется: страница привязки спрашивает пароль
  от `admin`, которого нет.
- **Дальше источник в руках Forgejo.** Синхронизации ролей нет: новый грант в
  Zitadel не даёт прав, удаление не отбирает.
- **`DISABLE_REGISTRATION: true` не мешает автосозданию через OIDC** — оно
  проверяет отдельный флаг.

## Резервное копирование

**Не настроено**, и это главный незакрытый пункт: под `shared` задуман
ObjectStore + ScheduledBackup в RustFS (Barman Cloud Plugin), см.
`platform/casa/cnpg/README.md`. Сейчас репозитории (PVC) и база (CNPG) живут без
бэкапов, а `longhorn-retain` защищает только от удаления PVC.

Второй путь — push-зеркало в GitHub: git распределённый, код переживёт потерю
сервера. Планируемый порядок: сначала зеркало, потом перенос `origin`.

## Грабли, проверенные на стенде

- **`lookup` в чарте ломается под Argo.** Argo рендерит без доступа к кластеру,
  поэтому генерируемый пароль админа менялся бы при каждом sync. Лечится
  `gitea.admin.existingSecret`.
- **Пины образов: тег называет версию, digest даёт воспроизводимость.** Для
  `docker:dind` тег версионный только у апстрима: в зеркале
  `data.forgejo.org/oci/docker` есть лишь плавающие `29-dind` и `29-cli`, и
  digest плавающего тега умирает при перезаливке индекса — под уходит в
  `ImagePullBackOff` (#716). Поэтому dind берётся из Docker Hub явным
  patch-тегом с digest. Обновление — руками: новый тег, новый digest. У образа
  Forgejo Renovate поднимает только `image.tag`, поэтому `image.digest` правится
  руками вместе с тегом.

Эксплуатация — в `RUNBOOK.md`.
