# Проверка подписей сторонних образов

Forgejo CI проверяет подписи образов `ghcr.io/cloudnative-pg/postgresql`, указанных в полях `image` YAML-файлов `apps/casa/*/manifests/` и `platform/casa/*/manifests/`, включая вложенные каталоги. Проверяются только однострочные литералы; Helm charts и значения Argo CD в эту проверку не входят. Остальные образы не проверяются и не считаются доверенными на основании зелёного статуса CI.

Для каждого найденного образа обязателен digest SHA-256. Cosign проверяет подпись по [правилам издателя CloudNativePG](https://github.com/cloudnative-pg/postgres-containers#image-signing): identity workflow репозитория `cloudnative-pg/postgres-containers` и OIDC issuer GitHub Actions. Один digest проверяется один раз. Ошибка проверки или отсутствие подходящих образов завершает job с ошибкой.

Бинарник Cosign берётся из RustFS, его SHA-256 закреплён в `apps/casa/rustfs/manifests/artifacts.tsv`. Проверка требует доступности registry и инфраструктуры Sigstore. Подпись подтверждает происхождение и целостность образа, но не отсутствие уязвимостей.
