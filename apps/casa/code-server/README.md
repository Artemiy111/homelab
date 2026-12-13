# code-server

VS Code в браузере. URL: `https://code.example.com/`.

Домашний каталог и рабочее пространство — статические `local` PV с node affinity:
планировщик видит привязку и не переносит под на другую ноду.

Штатный entrypoint образа использует setuid-бинарь `fixuid`, чтобы переназначить
владельца `/home/coder`. С `runAsNonRoot` и запретом повышения привилегий `fixuid`
не может сделать `chown`, и контейнер падает. Поэтому code-server стартует
напрямую, минуя entrypoint.

Эксплуатация — в `RUNBOOK.md`.
