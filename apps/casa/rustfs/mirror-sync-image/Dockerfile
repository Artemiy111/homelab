FROM amazon/aws-cli:2.42.7@sha256:ada60c30ec4b9883051944b5bdc75a4cf3f7efd848b5e106a70bb4bdef373aa0

RUN dnf install -y git tar gzip \
    && dnf clean all \
    && rm -rf /var/cache/dnf
