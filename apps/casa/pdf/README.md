# Stirling PDF

Веб-сервис для операций с PDF. URL: `https://pdf.example.com/`.

`/configs` в томе хранит настройки и базу пользователей — включать в бэкап.
Файлы, сохранённые пользователями на сервере, лежат в `/storage`.
Админ — `kv/pdf/secret`, ключи `PDF_ADMIN_USERNAME` и `PDF_ADMIN_PASSWORD`.
Дополнительные OCR-языки кладутся в `tessdata` на томе.

## Образ

Из Docker Hub `stirlingtools/stirling-pdf`, а не из `docker.stirlingpdf.com`:
вендорский домен за Cloudflare проксирует Hub, и квота анонимных запросов
считается по адресу прокси-ноды. Она выедена постоянно, поэтому манифест тега
отвечает `429` и дайджест не читается. Индекс в Hub несёт тот же дайджест.

## Права

Не-root через `PUID=1000` и `PGID=1000`; entrypoint понижает права
`setpriv`/`su`. `no-new-privileges` включён.

Все capabilities сняты, возвращены только нужные:

- `CAP_SETUID`/`CAP_SETGID` — `setpriv`;
- `CAP_CHOWN` — владелец смонтированных томов;
- `CAP_DAC_OVERRIDE` — рабочие каталоги в root-owned путях.

Без `SETUID`/`SETGID` `setpriv` падает, без `DAC_OVERRIDE` приложение не
создаёт каталоги.

## Память и CPU

JVM на JDK 25 видит RAM хоста, поэтому есть лимит контейнера и
`JAVA_CUSTOM_OPTS=-Xmx640m`; образ подстраивает RAM-проценты и метаспейс.

Лимит CPU — потолок на всплеск, не бронь: старт JVM забирает ядро на минуты.
При малом лимите троттлинг растягивает старт за окно `startupProbe`, и под
убивается по кругу. Окно старта — `failureThreshold × periodSeconds`;
`periodSeconds` и `timeoutSeconds` равны, иначе окно вдвое короче.

Рабочий сервис ест ~850 MiB. Меньше без отключения LibreOffice не сжать.

Первый вход и проверка — в `RUNBOOK.md`.
