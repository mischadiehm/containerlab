ARG BASE_IMAGE
FROM ${BASE_IMAGE}

RUN sha256sum /start.sh /diskimage/*.img > /tmp/upstream.sha256 \
    && apk add --no-cache iproute2-tc \
    && tc -V \
    && sha256sum -c /tmp/upstream.sha256 \
    && rm /tmp/upstream.sha256
