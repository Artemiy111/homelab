# OpenArtifact

Self-hosted артефакт-репозиторий: один Go-бинарь с UI, принимает и раздаёт
пакеты (npm, PyPI, Docker/OCI, Helm, Go, Maven, Debian, RPM и другие) с hosted-,
proxy- и group-репозиториями, RBAC и сканированием. Ставится Helm-чартом.

Одна точка для артефактов сборок и зеркал: npm-, Go- и OCI-прокси обслуживают
CI и job-образы, raw-прокси GitHub — бинарники гейтов (ShellCheck, actionlint,
kubeconform, tflint, trivy, kube-linter, gitleaks, cosign, bun).

## Репозитории

| Имя | Тип | Назначение |
|---|---|---|
| `go-proxy` | Go proxy | кэш модулей; `.../repos/go-proxy` |
| `npm-proxy` | proxy | кэш `registry.npmjs.org`; `.../repos/npm-proxy/` |
| `oci-proxy` | Docker group | образы Forgejo Runner: `oci-proxy-ghrc` (GHCR), `oci-proxy-dockerhub` (Docker Hub), анонимно по HTTPS |
| `raw-proxy-github` | raw proxy | бинарники гейтов из GitHub Releases |

`GOSUMDB` — `sum.golang.org <URL-прокси>/sumdb/sum.golang.org`. Список
репозиториев живёт в самом OpenArtifact (UI/REST), не в git.

## Устройство

- Один процесс (роль `all`): API, UI и фоновые задачи. Разделение на
  `web`/`worker` нужно только при S3 или RWX; здесь filesystem на RWO — одна
  реплика и `Recreate`.
- Метаданные — PostgreSQL в `shared`; роль и база `openartifact`.
- Блобы — filesystem на Longhorn, класс `longhorn-retain`.
- Метрики `/metrics` анонимны, доступ режет NetworkPolicy; скрейп —
  `VMServiceScrape`.

## Секреты

| Путь Vault | Что |
|---|---|
| `kv/openartifact/db` | пароль БД |
| `kv/openartifact/secrets` | ключ шифрования кредов и ключ подписи OIDC/SAML |
| `kv/openartifact/bootstrap` | пароль первого админа, только для пустой базы |

`OPENARTIFACT_SECRET_KEY` менять нельзя: после потери сохранённые креды
нечитаемы.

## Ограничения

- Нет SSO: локальный RBAC. `baseUrl` фиксирован, после включения SAML его не
  сменить.
- Одна реплика: простой при рестарте, но это не критичный путь.
- Сканеры: OSV работает без настройки; Trivy и Grype в auto-install, бинари
  качаются по sha256 и обновляются вместе с сервером. Кэш — отдельный том
  `longhorn-retain`.
- Бэкап тома — `oa backup`; без него артефакты не восстановить.

Процедуры — в `RUNBOOK.md`.
