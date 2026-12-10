# Zot

Zot — лёгкий OCI-реестр, используемый как **pull-through кэш** внешних реестров
для OCI-образов. Первый pull образа идёт в upstream
(`ghcr.io`, `docker.io`, `data.forgejo.org`), дальше образ отдаётся из
локального хранилища.

Job-образы Forgejo Runner загружаются через OpenArtifact. Кластерные образы
(kubelet/containerd) через Zot не проходят.

## Как это работает

- Zot слушает `:5000` в контейнере (это `targetPort` Service'а), а наружу
  Service отдаёт его на стандартном порту 80. По конфигу Zot знает
  upstream-реестры (`extensions.sync.registries`), каждый с `onDemand: true` —
  это и есть pull-through: образ скачивается при первом запросе, затем отдаётся
  локально.
- `http.compat: ["docker2s2"]` + `preserveDigest: true` сохраняют исходный
  формат и дайджест образов.
- `accessControl` с единственным `anonymousPolicy: ["read"]` — режим
  «anonymous-only»: анонимный pull разрешён,
  push запрещён. Смешивать с аутентификацией нельзя: тогда Zot отдаёт 401 на
  `/v2/` для Docker-клиентов и анонимный pull ломается
  ([authn-authz](https://zotregistry.dev/v2.1.21/articles/authn-authz/)).
- Zot отдаётся по HTTP; Docker-клиенту требуется соответствующая настройка
  `insecure-registries`.

## Ограничение: Docker Hub vs остальные реестры

Docker-демон умеет `registry-mirrors` **только для Docker Hub**. Поэтому
подменить реестр «зеркалом» для `ghcr.io`/`quay.io` нельзя — там путь кэша
указывается явно: `docker pull zot.zot.svc.cluster.local/ghcr.io/<образ>`.

Эксплуатация — в `RUNBOOK.md`.
