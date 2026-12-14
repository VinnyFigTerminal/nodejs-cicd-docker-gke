#!/usr/bin/env bash
set -euo pipefail

docker compose pull app
previous_container=$(docker compose ps --all --quiet app)
previous_image=""
if [[ -n "$previous_container" ]]; then
  previous_image=$(docker inspect --format '{{.Config.Image}}' "$previous_container")
fi

if docker compose up --detach --wait --wait-timeout 60; then
  docker compose ps
  exit 0
fi

docker compose logs --tail 50 app || true
if [[ -n "$previous_image" ]]; then
  DEPLOY_IMAGE="$previous_image" docker compose up --detach --wait --wait-timeout 60
else
  docker compose down
fi
exit 1
