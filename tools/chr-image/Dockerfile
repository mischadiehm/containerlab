ARG BASE_IMAGE
FROM ${BASE_IMAGE} AS upstream

FROM upstream AS patched
COPY start.sh.diff start.sh.sha256 /tmp/
RUN sha256sum -c /tmp/start.sh.sha256 \
    && apk add --no-cache patch \
    && cp /start.sh /tmp/start.sh \
    && patch --batch --forward --fuzz=0 /tmp/start.sh /tmp/start.sh.diff \
    && sh -n /tmp/start.sh

FROM upstream
RUN sha256sum /diskimage/*.img > /tmp/guest.sha256 \
    && apk add --no-cache iproute2-tc \
    && mkdir -p /etc/chr/start.d \
    && tc -V \
    && sha256sum -c /tmp/guest.sha256 \
    && rm /tmp/guest.sha256
COPY --from=patched --chmod=755 /tmp/start.sh /start.sh
