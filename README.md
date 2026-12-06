# Open VSX Nginx proxy

The service proxies Open VSX, rewrites registry and storage URLs to your public address, and permits cross-origin requests from code-server. By default Docker publishes port **80** and persists eligible cached responses in a named volume. The HTTP `/healthz` endpoint checks Nginx itself; it does not check Open VSX availability. TLS is not configured in this container; HTTPS requires an external TLS-terminating load balancer or reverse proxy.

## Configuration and deployment

Configure these values in `compose.yaml` or provide them via shell environment variables or a Compose `.env` file:

| Variable | Default | Description |
| --- | --- | --- |
| `HTTP_PORT` | `80` | Host port published by Docker. |
| `LISTEN_PORT` | `80` | Port Nginx listens on inside the container. |
| `HOST_NAME` | `localhost` | Public hostname and optional port used in rewritten URLs; omit the scheme. |

For example, to run locally on port 8080, create a `.env` file alongside `compose.yaml`:

```dotenv
HTTP_PORT=8080
LISTEN_PORT=8080
HOST_NAME=localhost:8080
```

Set `HOST_NAME` to the address clients use to reach the proxy, including the port if a nonstandard port is visible to clients. For example, if an ALB exposes standard HTTPS at `proxy.example.com`, set `HOST_NAME=proxy.example.com`. Use a single concrete hostname, not a wildcard or a list of names. Nginx handles requests as the default server without matching a configured server name.

Configure DNS and any firewall/router to reach the published port. Test the example above with `curl http://localhost:8080/api/redhat/java` or `curl http://localhost:8080/healthz`.

Start or rebuild with `docker compose up -d --build`, check status with `docker compose ps`, and stop with `docker compose down`. The cache survives container recreation and `docker compose down`; `docker compose down -v` deletes it.

If TLS terminates at an external proxy, configure that proxy to forward requests to the published host port and set `X-Forwarded-Proto: https`. Rewritten URLs use HTTPS when that header is present; direct HTTP requests receive HTTP URLs. Configure the external proxy to overwrite this header rather than passing untrusted client values through.

The cache respects upstream cache-control headers, and authenticated or cookie-bearing requests bypass it. POST requests are forwarded but not cached. Registry files, including icons and VSIX downloads, redirected to the known `openvsx.eclipsecontent.org` storage host are fetched and cached by Nginx; redirects to other storage hosts are passed through to clients instead. Absolute links to that storage host are rewritten through a fixed proxy path. Images hosted by unrelated third parties in extension content are not proxied.

## Client configuration

For code-server, set `EXTENSIONS_GALLERY` to the following, replacing `proxy.example.com` with your configured public host and port:

```json
{"serviceUrl":"https://proxy.example.com/vscode/gallery","itemUrl":"https://proxy.example.com/vscode/item","resourceUrlTemplate":"https://proxy.example.com/vscode/unpkg/{publisher}/{name}/{version}/{path}"}
```

For desktop VS Code, set the same object as `extensionsGallery` in the installation's `product.json`. Changes to an installation may be overwritten by updates. If accessing the service directly over HTTP instead, use it only on a trusted network and change these URLs to `http`.