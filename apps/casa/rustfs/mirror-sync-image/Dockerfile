FROM amazon/aws-cli:2.43.2@sha256:a78e90514d530c381797ce712a684c3213a0ef12b984837891041aa35766fd49

RUN dnf install -y git tar gzip \
    && dnf clean all \
    && rm -rf /var/cache/dnf
