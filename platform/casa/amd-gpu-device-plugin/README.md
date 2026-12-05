# AMD GPU device plugin

Публикует встроенный GPU узла (AMD Radeon 680M) как расширенный ресурс
`amd.com/gpu` через kubelet device plugin API. Потребитель один — Jellyfin:
ему нужен `/dev/dri/renderD128` для VAAPI, и раньше он монтировал hostPath
`/dev/dri` напрямую, из-за чего namespace `jellyfin` обязан был быть
`privileged`.

С плагином доступ к устройству выдаёт kubelet по запросу
`resources.limits.amd.com/gpu: 1`, hostPath из пода Jellyfin уходит, а его
namespace может быть `restricted`. Сам плагин привилегирован по устройству:
регистрирует сокет в `/var/lib/kubelet/device-plugins` на узле и читает
`/sys`, поэтому живёт в отдельном privileged namespace, а не в namespace
потребителя.

Intel-плагин (`gpu.intel.com/i915`) на этой ноде не применим: GPU на узле —
AMD (PCI vendor `0x1002`), устройства i915 там нет.

DaemonSet собран по апстримному `k8s-ds-amdgpu-dp.yaml` из репозитория
ROCm/k8s-device-plugin, образ запинен дайджестом.
