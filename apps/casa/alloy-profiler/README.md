# Alloy Profiler

Alloy в режиме eBPF-сэмплирования профилей: снимает стеки процессов своей ноды и
шлёт в `apps/casa/pyroscope`.

Отдельно от `apps/casa/alloy`, потому что пайплайн логов намеренно hardened
(`runAsNonRoot`, `drop: ALL`, без hostPath). eBPF требует root и
`CAP_SYS_ADMIN`. Привилегии взяты списком capabilities, а не
`privileged: true`.

`/sys/fs/bpf` смонтирован с `mountPropagation: HostToContainer` и общий с Beyla:
pinned BPF-карты должны совпадать, иначе связка «трейс → профиль» не работает.
