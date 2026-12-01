FROM amazon/aws-cli:2.43.0@sha256:6e08ed820312fb8d9046b999a92a20c542def4c7731db8117f79537795d4020c

RUN dnf install -y git tar gzip \
    && dnf clean all \
    && rm -rf /var/cache/dnf
