# Open VSX Nginx proxy

The service proxies Open VSX at `https://vsx.ronzhong.net`, rewrites registry and storage URLs in responses, and permits cross-origin requests from code-server. Docker publishes port **80** and persists eligible cached responses in a named volume. The HTTP `/healthz` endpoint checks Nginx itself; it does not check Open VSX availability. TLS is not configured in this container; HTTPS requires an external TLS-terminating load balancer or reverse proxy.

## DNS and deployment

Configure DNS and any firewall/router to reach this host on port 80. Test with `curl http://vsx.ronzhong.net/api/redhat/java` or `curl http://localhost/healthz` locally.

Start or rebuild with `docker compose up -d --build`, check status with `docker compose ps`, and stop with `docker compose down`. The cache survives container recreation and `docker compose down`; `docker compose down -v` deletes it.

The optional `HTTP_PORT` environment variable changes the published host port. If TLS terminates at an external proxy, configure that proxy to forward requests to this service on port 80 and set `X-Forwarded-Proto: https`. Rewritten URLs use HTTPS when that header is present; direct HTTP requests receive HTTP URLs. Configure the external proxy to overwrite this header rather than passing untrusted client values through.

The cache respects upstream cache-control headers, and authenticated or cookie-bearing requests bypass it. POST requests are forwarded but not cached. Registry files, including icons and VSIX downloads, redirected to the known `openvsx.eclipsecontent.org` storage host are fetched and cached by Nginx; redirects to other storage hosts are passed through to clients instead. Absolute links to that storage host are rewritten through a fixed proxy path. Images hosted by unrelated third parties in extension content are not proxied.

## Client configuration

For code-server, set `EXTENSIONS_GALLERY` to:

```json
{"serviceUrl":"https://vsx.ronzhong.net/vscode/gallery","itemUrl":"https://vsx.ronzhong.net/vscode/item","resourceUrlTemplate":"https://vsx.ronzhong.net/vscode/unpkg/{publisher}/{name}/{version}/{path}"}
```

For desktop VS Code, set the same object as `extensionsGallery` in the installation's `product.json`. Changes to an installation may be overwritten by updates. If accessing the service directly over HTTP instead, use it only on a trusted network and change these URLs to `http`.