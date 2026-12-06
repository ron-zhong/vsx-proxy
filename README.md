# Open VSX Nginx proxy

The service proxies Open VSX at `http://vsx.ronzhong.net`, rewrites Open VSX URLs in responses, and permits cross-origin requests from code-server. Docker publishes port **80** and persists eligible cached responses in a named volume. The HTTP `/healthz` endpoint checks Nginx itself; it does not check Open VSX availability. TLS is not configured in this container; add TLS at an external load balancer or reverse proxy if needed.

## DNS and deployment

Configure DNS and any firewall/router to reach this host on port 80. Test with `curl http://vsx.ronzhong.net/api/redhat/java` or `curl http://localhost/healthz` locally.

Start or rebuild with `docker compose up -d --build`, check status with `docker compose ps`, and stop with `docker compose down`. The cache survives container recreation and `docker compose down`; `docker compose down -v` deletes it.

The optional `HTTP_PORT` environment variable changes the published host port. If TLS terminates at an external proxy, configure that proxy to forward requests to this service on port 80.

The cache respects upstream cache-control headers, and authenticated or cookie-bearing requests bypass it. POST requests are forwarded but not cached. VSIX downloads redirected to the known `openvsx.eclipsecontent.org` storage host are fetched and cached by Nginx; redirects to other storage hosts are passed through to clients instead.

## Client configuration

For code-server, set `EXTENSIONS_GALLERY` to:

```json
{"serviceUrl":"http://vsx.ronzhong.net/vscode/gallery","itemUrl":"http://vsx.ronzhong.net/vscode/item","resourceUrlTemplate":"http://vsx.ronzhong.net/vscode/unpkg/{publisher}/{name}/{version}/{path}"}
```

For desktop VS Code, set the same object as `extensionsGallery` in the installation's `product.json`. Changes to an installation may be overwritten by updates. Because this endpoint uses plain HTTP, use it only on a trusted network or put it behind an HTTPS-terminating proxy.