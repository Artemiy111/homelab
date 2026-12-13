# OpenArtifact

Self-hosted артефакт-репозиторий: один Go-бинарь со встроенным веб-UI, который
принимает и раздаёт пакеты десятков форматов (npm, PyPI, Docker/OCI, Helm, Go,
Maven, Debian, RPM и другие) с hosted-, proxy- и group-репозиториями, RBAC и
сканированием. Ставится официальным Helm-чартом.

## Зачем

Единая точка для артефактов сборок и зеркал внешних реестров: один юнит вместо
решения под каждый формат. npm-, Go- и OCI-прокси обслуживают установки и job-образы в CI, а raw-прокси GitHub —
бинарники гейтов: ShellCheck, actionlint, kubeconform, tflint, trivy,
kube-linter, gitleaks, cosign и bun. Остальные форматы переезжают по мере накопления
опыта эксплуатации.

## Репозитории

| Имя | Тип | Назначение |
| --- | --- | --- |
| `go-proxy` | Go proxy | кэш Go-модулей; клиентский URL `https://openartifact.biplane.casa/repos/go-proxy`, из кластера — `http://openartifact.openartifact.svc.cluster.local:8080/repos/go-proxy` |
| `npm-proxy` | proxy | кэш `registry.npmjs.org`; клиентский URL `https://openartifact.biplane.casa/repos/npm-proxy/`, из кластера — `http://openartifact.openartifact.svc.cluster.local:8080/repos/npm-proxy/` |
| `oci-proxy` | Docker group | OCI-образы для Forgejo Runner; участники: `oci-proxy-ghrc` (GHCR), `oci-proxy-dockerhub` (Docker Hub); анонимное чтение через HTTPS |
| `raw-proxy-github` | raw proxy | бинарники гейтов CI из GitHub Releases; Go, Helm, схемы kubeconform и Terraform остаются в зеркале RustFS |

Для проверки контрольных сумм через тот же прокси `GOSUMDB` задаётся как
`sum.golang.org <URL-прокси>/sumdb/sum.golang.org`. Для приватных модулей
настройте `GOPRIVATE` под свои пути: Go не отправляет такие запросы к публичному
прокси и базе контрольных сумм.

Список репозиториев — источник правды в самом OpenArtifact (UI/REST API), не
в git: создание и удаление — ручные операции с админ-токеном.

## Как устроен

- Один процесс (роль `all`): HTTP API, UI и фоновые задачи в одном поде.
  Разделение на `web`/`worker` имеет смысл только при объектном хранилище или
  RWX-томе — здесь filesystem на RWO, поэтому одна реплика и стратегия
  Recreate.
- Метаданные в PostgreSQL: общая база в кластере `shared` (namespace
  `databases`), роль и база `openartifact`, пароль из Vault через два
  `VaultStaticSecret` — по правилу двух потребителей из ADR 0006.
- Блобы на filesystem в Longhorn (класс longhorn-retain: удаление PVC не должно
  стирать артефакты). S3/Garage и прочие бэкенды чарт поддерживает, но для
  одной ноды лишняя зависимость; переезд на объектное хранилище возможен без
  переустановки, если артефактов станет много.
- Секреты из Vault: `openartifact/db` (пароль БД), `openartifact/secrets`
  (ключ шифрования хранимых кредов и ключ подписи OIDC/SAML-состояния),
  `openartifact/bootstrap` (пароль первого админа, применяется только к пустой
  базе). Значение `OPENARTIFACT_SECRET_KEY` неизменно: после его потери
  сохранённые креды нечитаемы.
- Метрики `/metrics` отвечают анонимно, доступ режет NetworkPolicy namespace:
  снаружи ходят Envoy Gateway, ns `forgejo` и `forgejo-runners` (npm-клиенты CI на
  порт 8080), поды самого namespace и vmagent. Скрейп — `VMServiceScrape`
  рядом с манифестами.

## Чего нет и осознанные ограничения

- Нет SSO: собственный RBAC OpenArtifact с локальными пользователями. OIDC
  через Zitadel можно включить позже — `baseUrl` уже фиксирован, менять его
  после включения SAML нельзя.
- Одна реплика: недоступен на время рестарта, но артефакт-репозиторий — не
  критичный путь кластера.
- Сканеры уязвимостей: встроенный OSV работает без настройки; Trivy и Grype
  включены в режиме auto-install — сервер сам скачивает пиннованные,
  проверенные по sha256 релизы бинарей в кэш при старте и в фоне обновляет их
  базы уязвимостей. Кэш — отдельный том longhorn-retain: без него базы
  перекачивались бы на каждый рестарт. Бинари не в образе, поэтому обновление
  версий сканеров происходит вместе с обновлением сервера (версия пиннута в
  сервере, не в чарте).
- Бэкапы тома артефактов — процедура `oa backup` из RUNBOOK; при потере тома
  Longhorn восстановить артефакты нельзя, бэкапы надо держать актуальными.

Процедуры — [RUNBOOK.md](RUNBOOK.md).
