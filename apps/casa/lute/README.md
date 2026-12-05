# Lute

Lute — веб-приложение для чтения и изучения иностранных языков (Language
Utilities for Tracking Exposure).

## Понижение привилегий

Контейнер работает от uid/gid 1000 (`runAsUser`/`runAsGroup`/`runAsNonRoot` на
поде и контейнере, `fsGroup: 1000`, capabilities только drop ALL, без
`DAC_OVERRIDE`), namespace — `restricted`.

Данные и бэкапы на PVC принадлежат uid 1000: владение мигрировано разовым
Job'ом (`chown -R 1000:1000` на обоих томах) после VolumeSnapshot'ов
`lute-data-pre-2006` и `lute-backup-pre-2006` в namespace `lute` — снапшоты
служат точкой отката миграции.

Каталог pythainlp приложение ищет через домашний каталог: для uid без записи
в `/etc/passwd` он без явного `HOME` разрешается в `/`, и старт падал с
`Read-only file system: '/pythainlp-data'`. Поэтому в манифесте заданы
`HOME=/root` (`/root` — emptyDir на 0777, `pythainlp-data` создаётся внутри
него) и отдельный emptyDir в `/pythainlp-data`.

Свежий под стартует дольше окна liveness в 120 секунд (инициализация
парсеров при пустом emptyDir), поэтому у контейнера есть startupProbe
с окном 300 секунд по политике проб репозитория.
