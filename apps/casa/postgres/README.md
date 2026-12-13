# PostgreSQL playground

Тестовый PostgreSQL с веб-интерфейсом pgweb. Порт `5432` наружу не публикуется:
к базе ходят через pgweb или из терминала внутри кластера.

База — PostgreSQL общего кластера CNPG `shared`; роль и база `playground`
объявлены в `platform/casa/cnpg/`. Пароль роль берёт из Secret `postgres-db-auth`,
pgweb — из `postgres` (`POSTGRES_PASSWORD`), в `PGWEB_DATABASE_URL` меняется
только хост.
