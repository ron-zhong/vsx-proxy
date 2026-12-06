Here is a complete, production-ready Docker setup configured specifically for `vsx.ronzhong.net` that handles both desktop **VS Code** and browser-based **code-server** (including CORS preflights, URL rewriting via `sub_filter`, and local `.vsix` disk caching).

### 1. Project Structure

Create a directory on your host machine with the following files:

```text
openvsx-proxy/
├── Dockerfile
├── docker-compose.yml
├── nginx.conf
└── certs/
    ├── vsx.ronzhong.net.crt
    └── vsx.ronzhong.net.key

```

---

### 2. Create `nginx.conf`

Save the following configuration to `nginx.conf`. This sets up TLS termination for `vsx.ronzhong.net`, injects CORS headers for `code-server`, rewrites upstream `open-vsx.org` links in API responses to `vsx.ronzhong.net`, and caches downloaded `.vsix` packages on disk.

```nginx
proxy_cache_path /var/cache/nginx/openvsx levels=1:2 keys_zone=openvsx_cache:20m max_size=20g inactive=30d use_temp_path=off;

server {
    listen 80;
    server_name vsx.ronzhong.net;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl;
    http2 on;
    server_name vsx.ronzhong.net;

    ssl_certificate     /etc/nginx/certs/vsx.ronzhong.net.crt;
    ssl_certificate_key /etc/nginx/certs/vsx.ronzhong.net.key;
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_ciphers         HIGH:!aNULL:!MD5;

    # Increase buffer sizes for large extension query JSON payloads
    proxy_buffer_size          128k;
    proxy_buffers              4 256k;
    proxy_busy_buffers_size    256k;

    location / {
        # Handle browser CORS preflight requests from code-server
        if ($request_method = 'OPTIONS') {
            add_header 'Access-Control-Allow-Origin' '*' always;
            add_header 'Access-Control-Allow-Methods' 'GET, POST, OPTIONS' always;
            add_header 'Access-Control-Allow-Headers' 'Content-Type, Authorization, X-Requested-With, X-Market-Client-Id, X-Market-User-Id' always;
            add_header 'Access-Control-Max-Age' 1728000;
            return 204;
        }

        # Strip upstream CORS headers to prevent duplicate header browser errors
        proxy_hide_header 'Access-Control-Allow-Origin';
        proxy_hide_header 'Access-Control-Allow-Methods';
        proxy_hide_header 'Access-Control-Allow-Headers';

        # Inject CORS headers for code-server web clients
        add_header 'Access-Control-Allow-Origin' '*' always;
        add_header 'Access-Control-Allow-Methods' 'GET, POST, OPTIONS' always;
        add_header 'Access-Control-Allow-Headers' 'Content-Type, Authorization, X-Requested-With, X-Market-Client-Id, X-Market-User-Id' always;

        proxy_pass https://open-vsx.org;
        proxy_ssl_server_name on;
        proxy_set_header Host open-vsx.org;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # Disable upstream compression so sub_filter can rewrite response bodies
        proxy_set_header Accept-Encoding "";

        # Rewrite all open-vsx.org download/asset URLs to vsx.ronzhong.net
        sub_filter 'https://open-vsx.org' 'https://vsx.ronzhong.net';
        sub_filter_once off;
        sub_filter_types application/json text/plain text/javascript;

        # Cache API metadata and .vsix binaries
        proxy_cache openvsx_cache;
        proxy_cache_key "$scheme$request_method$host$request_uri$request_body";
        proxy_cache_methods GET HEAD POST;
        proxy_cache_valid 200 302 24h;
        proxy_cache_valid 404 1m;
        proxy_cache_use_stale error timeout updating http_500 http_502 http_503 http_504;
        add_header X-Cache-Status $upstream_cache_status;
    }
}

```

*(Note: If you terminate TLS upstream at Cloudflare Tunnel or an AWS ALB instead of inside this Nginx container, remove the `ssl_*` directives, change `listen 443 ssl;` to `listen 80;`, and omit the HTTP-to-HTTPS redirect block.)*

---

### 3. Create `Dockerfile`

Save this as `Dockerfile`:

```dockerfile
FROM nginx:1.27-alpine

# Create persistent cache directory owned by nginx user
RUN mkdir -p /var/cache/nginx/openvsx && \
    chown -R nginx:nginx /var/cache/nginx/openvsx

# Remove default Nginx site and copy Open VSX proxy configuration
RUN rm -f /etc/nginx/conf.d/default.conf
COPY nginx.conf /etc/nginx/conf.d/openvsx.conf

EXPOSE 80 443

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD wget --no-check-certificate -qO- https://localhost/api/-/stats >/dev/null 2>&1 || exit 1

```

---

### 4. Create `docker-compose.yml`

Save this as `docker-compose.yml`:

```yaml
services:
  openvsx-proxy:
    build:
      context: .
      dockerfile: Dockerfile
    image: openvsx-proxy:latest
    container_name: openvsx-proxy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./certs:/etc/nginx/certs:ro
      - openvsx_cache:/var/cache/nginx/openvsx

volumes:
  openvsx_cache:

```

---

### 5. Build, Launch, and Verify the Container

1. **Place your TLS certificate and private key** into `./certs/vsx.ronzhong.net.crt` and `./certs/vsx.ronzhong.net.key` (or generate a temporary self-signed pair for initial local testing: `openssl req -x509 -nodes -days 365 -newkey rsa:2048 -keyout certs/vsx.ronzhong.net.key -out certs/vsx.ronzhong.net.crt -subj "/CN=vsx.ronzhong.net"`).
2. **Build and start the service:**
```bash
docker compose up -d --build

```


*Verification:* Run `docker ps` and verify `openvsx-proxy` shows `(healthy)` under the `STATUS` column.
3. **Test CORS headers and `sub_filter` URL rewriting:**
```bash
# 1. Verify CORS preflight for code-server
curl -ik -X OPTIONS https://vsx.ronzhong.net/vscode/gallery/extensionquery \
  --resolve vsx.ronzhong.net:443:127.0.0.1 \
  -H "Origin: https://code.ronzhong.net"

# 2. Verify JSON URL rewriting from open-vsx.org to vsx.ronzhong.net
curl -sk https://vsx.ronzhong.net/api/redhat/java \
  --resolve vsx.ronzhong.net:443:127.0.0.1 | grep -o "https://vsx.ronzhong.net/api/redhat/java[^\"]*" | head -n 3

```


*Verification:* The first command should return `HTTP/2 204` with `access-control-allow-origin: *`, and the second command should print `.vsix` asset URLs rewritten to `[https://vsx.ronzhong.net/](https://vsx.ronzhong.net/)...`.

---

### 6. Configure Your Clients

#### A. For `code-server` (Environment Variable)

Inject the `EXTENSIONS_GALLERY` variable into your `code-server` container or workspace environment (and ensure the container trusts your root CA if using an internal certificate):

```bash
export EXTENSIONS_GALLERY='{"serviceUrl": "https://vsx.ronzhong.net/vscode/gallery", "itemUrl": "https://vsx.ronzhong.net/vscode/item", "resourceUrlTemplate": "https://vsx.ronzhong.net/vscode/unpkg/{publisher}/{name}/{version}/{path}"}'

```

*Verification:* Open `code-server` in your browser, open the Extensions sidebar, search for `Python` or `YAML`, and click **Install**—it will download and install directly through `vsx.ronzhong.net`.

#### B. For Desktop VS Code (`product.json`)

Replace the `"extensionsGallery"` block in your VS Code installation's `product.json` file:

```json
"extensionsGallery": {
  "serviceUrl": "https://vsx.ronzhong.net/vscode/gallery",
  "itemUrl": "https://vsx.ronzhong.net/vscode/item",
  "resourceUrlTemplate": "https://vsx.ronzhong.net/vscode/unpkg/{publisher}/{name}/{version}/{path}"
}

```

*Verification:* Restart desktop VS Code, install any extension from the Extensions view, and inspect the response header `X-Cache-Status: HIT` on subsequent downloads via `curl -Ik [https://vsx.ronzhong.net/api/redhat/java](https://vsx.ronzhong.net/api/redhat/java) --resolve vsx.ronzhong.net:443:127.0.0.1`.