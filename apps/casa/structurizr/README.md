# Structurizr

Structurizr vNext (open-core) для диаграмм C4. URL:
`https://structurizr.example.com/` за oauth2-proxy.

## Образ

`structurizr/onpremises:latest` — заглушка: печатает баннер и завершается.
Пребилт-образ vNext требует платной лицензии. Поэтому образ собирается из
исходников: `Dockerfile` клонирует upstream на теге `v2026.06.28` и кладёт
`server` в `eclipse-temurin:21-alpine`.

Образ публикуется в приватный Yandex Cloud Registry, в `image` стоит дайджест.
У узла есть `imagePullSecrets` из Vault: сервисный аккаунт с ролью
`cloud-registry.artifacts.puller` и API-ключ. Приватный реестр выбран потому, что
ключ pull-only и отзывается одной командой.

Следствия:

- **Сборка под `linux/amd64`**: узел amd64, мак обычно arm64.
- **Обновление — rebuild + push + правка дайджеста**, а не смена тега.
- **У API-ключа есть срок:** пропуск ротации даёт `ImagePullBackOff`.
- PNG/SVG через Playwright недоступны: нужен тег `-playwright`.

Контейнер работает от `1000:1000` — владелец `/storage/apps/structurizr`, root
не нужен.

## Конфигурация

Настройки (DSL-редактор и базовый URL) — в ConfigMap `structurizr-properties`,
монтируется в `structurizr.properties`. Доступ закрыт forward auth на HTTPRoute:
своей аутентификации у open-core сборки нет.

## Workspace

`homelab.dsl` в Git — источник правды для диаграмм C4 всех сервисов.

| Где | Что |
|---|---|
| Git (`structurizr/`) | `homelab.dsl`: модель, представления, стили |
| Сервер (`/storage/apps/structurizr`) | `workspace.json`, версии, превью — формат сервера, вручную не править |

Сервер не читает DSL из каталога данных: содержимое публикуется через workspace
API. Воркспейс `HomeLab` имеет id `1` и доступен по
`/workspace/1/diagrams`.

При push сервер отдаёт layout из UI, поэтому перерисовка не теряется. Правки
модели — только в `homelab.dsl`, иначе следующий push их перезапишет.

Сборка образа, создание воркспейса и публикация — в `RUNBOOK.md`.
