# LocalAI

URL: `https://localai.example.com`

Закреплённый CPU-образ `linux/amd64` для AMD Ryzen 7 6800H (8 ядер, AVX2).
Потоки LocalAI выбирает сам; квота CPU оставляет часть ядер вне предела. GPU не
пробрасываются.

Rootfs read-only, процесс непривилегированный, все capabilities сняты,
`no-new-privileges`, swap недоступен. Пишет только веса, backends, конфиг и
данные — они на томах. Каталог моделей — статический `local` PV с node affinity.

## Выключено

`syncPolicy.automated` убран: Argo создаёт Application, но сервис не
разворачивает. Namespace и поды появятся после ручного синка. Выключенное
состояние видно как постоянный `OutOfSync` — тот же приём, что у
`alloy-profiler`. Включение — вернуть `automated` и синкнуть.

Запуск и проверка — в `RUNBOOK.md`.
