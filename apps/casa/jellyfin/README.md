# Jellyfin

URL: `https://jellyfin.example.com/`. Читает медиатеку из `/storage/media` —
статический `local` PV с node affinity, под не уезжает на другую ноду.

`/config` и `/cache` сохраняются: учётки, библиотеки и метаданные переживают
пересоздание контейнера. Медиатека только для чтения: файлы кладутся на хост в
подкаталоги `/storage/media` и видны внутри `/media`.

AMD Radeon 680M выдаётся плагином устройств
(`platform/casa/amd-gpu-device-plugin`, ресурс `amd.com/gpu`) как
`/dev/dri/renderD128`; процесс в группе `render`.

Аппаратное декодирование и проверка — в `RUNBOOK.md`.
