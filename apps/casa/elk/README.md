# ELK

Стек Elasticsearch + Kibana + Filebeat заменён на Loki + Alloy. Отключён от
кластера, но манифесты сохранены: вернуться можно ручным синком Application
`elk`.

Application заведён **без automated sync**: Argo не разворачивает стек сам.
Подов нет: CR Elasticsearch и Kibana отсутствуют, а `Beat` filebeat без
ассоциации (`elasticsearchRef` указывает на отсутствующий `elk`), поэтому ECK не
создаёт DaemonSet. В namespace `logging` живы Namespace, две NetworkPolicy и
`Beat`; оператор ECK работает в `elastic-system`.

Namespace `logging` — `privileged`: filebeat идёт hostNetwork от root и читает
`/var/log/containers` и `/var/log/pods`.

## Перед ручным синком

- **Данные не сохранились:** PVC в `logging` нет, ECK создаст пустой том.
- **Маршрута к Kibana нет:** `kibana.example.com` не откроется, пока не добавлен
  `HTTPRoute`. `ServersTransport` лежит в `manifests/serverstransport.yaml`.
- **Filebeat встанет DaemonSet'ом** и начнёт слать логи в новый Elasticsearch;
  ILM ограничивает хранение 30 днями.

Синкать только `Namespace` можно выборочно: так выставлены PSS-лейблы
`privileged` без разворачивания стека.
