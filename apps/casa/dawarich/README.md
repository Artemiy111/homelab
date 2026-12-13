# Dawarich

История местоположений. URL: `https://dawarich.example.com/`.

База — выделенный кластер CNPG `dawarich-db` в этом юните: PostGIS нужен только
Dawarich, а расширение уровня базы в общем кластере делили бы соседи, и
обновление extension-образа перекатывало бы их вместе с ним.

## Один процесс

С 1.17 фоновые джобы (импорты, геокодинг, статистика, визиты) работают в
процессе веба: Sidekiq стартует из Puma. Отдельный воркер — вторая точка
монтирования RWO-томов `storage` и `watched`; на второй ноде он не поднимется.

Размен: импорт и веб делят cgroup, крупный импорт замедляет страницы. При
постоянных больших импортах воркер стоит вернуть отдельным подом.

`WEB_CONCURRENCY=0`, число джоб-потоков — `BACKGROUND_PROCESSING_CONCURRENCY`.
`RAILS_MAX_THREADS` не выставляется: от него считается пул БД.

## Права

Веб и джобы — от uid 1000, read-only rootfs, без capabilities и токена SA.
Владелец томов `storage` и `watched` — uid 1000, права даёт `fsGroup`.

Писать можно только в тома и два emptyDir: `/var/app/tmp` (импорты, mmap) и
`/tmp` (Ruby, Xvfb).

Два следствия read-only rootfs:

- Ruby не принимает world-writable каталог без sticky-бита, а emptyDir такой.
  `prepare-tmp` создаёт свой каталог 0700, `TMPDIR` смотрит туда.
- Puma не создаёт каталог pid-файла, поэтому `PIDFILE` в `/tmp`.

## Метрики

`/metrics` веба отдаёт и метрики процесса, и Sidekiq. yabeda-sidekiq в
embedded-режиме требует явного включения: процессов один, дублей нет. vmagent
скрейпит Service по кластерному адресу.

Приложение проверяет `Host` по `APPLICATION_HOSTS` и редиректит не-https,
поэтому vmagent передаёт `Host` и `X-Forwarded-Proto` вместе с basic auth.

Первый запуск и обновление — в `RUNBOOK.md`.
