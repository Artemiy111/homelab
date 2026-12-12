# archive/casa

Выведенные из эксплуатации юниты кластера `casa`.

## Кэш-прокси

Четыре кэш-прокси, которые заменил
[`openartifact`](../../apps/casa/openartifact/README.md): `ats` (HTTP-кэш релизов
GitHub и бинарей CI), `athens` (Go-модули), `verdaccio` (npm), `zot` (OCI-образы).
У каждого был кэш одного формата, свой namespace и свой PVC; `openartifact`
закрывает Go, npm, OCI и raw GitHub одним юнитом на общей базе PostgreSQL.

Содержимое этих юнитов — кэш, который восстанавливается из upstream при первом
запросе, поэтому ни namespace, ни том не держатся: удаление `Application` унесло
и то и другое.

## Выведенные приложения

- `beszel` — метрики хоста и Docker-контейнеров; данные на PVC и сокет удалены.
- `lute` — чтение и изучение иностранных языков; данные на PVC удалены.
- `mermaid-live-editor` — редактор Mermaid-диаграмм в браузере; данных не было.

Внутри — README, RUNBOOK и `manifests/` каждого юнита; `athens` и `zot` несли
ещё `scrape/` для VictoriaMetrics. Ничего из этого не деплоится.
