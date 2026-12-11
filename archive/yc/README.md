# archive/yc

Кластер `yc` в Yandex Managed Kubernetes целиком: доставка Flux, payload,
платформа и провижининг. Сам кластер и публичный вход через форвардер
`casa-edge` удалены.

| Каталог | Что |
| --- | --- |
| [`clusters/`](clusters/) | Flux: `gotk-components`, `GitRepository` на публичное зеркало, `Kustomization` на каждый юнит |
| [`apps/`](apps/) | `nexus`, `test-nginx`, `casa-edge` |
| [`platform/`](platform/) | Envoy Gateway, External Secrets, caretta, metrics-server, local-path-provisioner |
| [`infra/`](infra/) | terraform кластера, Nexus, TLS и state-backend, kubespray и инвентарь Ansible |

Каталог остаётся примером мультикластерной раскладки и доставки Flux
([ADR 0016](../../docs/adr/0016-multicluster-layout.md)); текст внутри описывает
прежнее устройство и не является действующей инструкцией. Почему архив —
[ADR 0018](../../docs/adr/0018-archive.md).
