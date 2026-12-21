FROM amazon/aws-cli:2.43.3@sha256:60216609894490414bd7b7e59738bd5fccbc885d131dd2d862c704766307c25d

RUN dnf install -y git tar gzip \
    && dnf clean all \
    && rm -rf /var/cache/dnf

USER 10001:10001
