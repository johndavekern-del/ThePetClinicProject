# syntax=docker/dockerfile:1.7

FROM alpine:3.23.2

RUN apk upgrade --no-cache \
    && apk add --no-cache \
      bash \
      ca-certificates \
      curl \
      postgresql16 \
      postgresql16-client \
      restic \
      tzdata \
    && addgroup -S -g 10002 backup \
    && adduser -S -D -H -u 10002 -G backup backup \
    && mkdir -p /work \
    && chown 10002:10002 /work

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PATH=/usr/lib/postgresql16/bin:/usr/bin:/bin

WORKDIR /work

USER 10002:10002

ENTRYPOINT ["/bin/bash", "-c"]
CMD ["restic version && pg_dump --version && pg_restore --version && curl --version | head -n 1"]
