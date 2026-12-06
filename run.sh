#!/bin/sh
set -eu

docker compose up -d

exec docker compose logs -f vsx-proxy