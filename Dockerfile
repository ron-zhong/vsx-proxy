FROM nginx:stable-alpine

ENV LISTEN_PORT=80 \
    HOST_NAME=localhost \
    NGINX_ENVSUBST_FILTER='^(LISTEN_PORT|HOST_NAME)$'

RUN mkdir -p /var/cache/nginx/openvsx \
    && chown nginx:nginx /var/cache/nginx/openvsx \
    && rm /etc/nginx/conf.d/default.conf

COPY nginx.conf /etc/nginx/templates/openvsx.conf.template

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD wget -q -O /dev/null "http://127.0.0.1:${LISTEN_PORT}/healthz" || exit 1