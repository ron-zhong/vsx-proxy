FROM nginx:stable-alpine

RUN mkdir -p /var/cache/nginx/openvsx \
    && chown nginx:nginx /var/cache/nginx/openvsx \
    && rm /etc/nginx/conf.d/default.conf

COPY nginx.conf /etc/nginx/conf.d/openvsx.conf

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1/healthz || exit 1