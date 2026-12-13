#!/bin/bash
# Container Pet: one JSON snapshot of docker/podman containers.
# Prefers a reachable docker daemon, falls back to podman (rootless included).
set -u

runtime="none"
daemon=false
list=""

if command -v docker >/dev/null 2>&1; then
  runtime=docker
  if timeout 2 docker ps -a >/dev/null 2>&1; then
    daemon=true
    list=$(timeout 3 docker ps -a --format '{{json .}}' 2>/dev/null \
      | jq -s '[.[] | {
          name: ((.Names // "") | split(",")[0]),
          state: ((.State // "") | ascii_downcase),
          status: (.Status // ""),
          image: (.Image // ""),
          restarts: 0,
          startedAt: 0,
          ports: ((.Ports // "")
            | [scan("([0-9.]+):([0-9]+)->([0-9]+)/([a-z]+)")]
            | map({ host_ip: .[0], host_port: (.[1] | tonumber), container_port: (.[2] | tonumber), protocol: .[3] }))
        }]')
  fi
fi

if [ "$daemon" != true ] && command -v podman >/dev/null 2>&1; then
  runtime=podman
  if timeout 3 podman ps -a >/dev/null 2>&1; then
    daemon=true
    list=$(timeout 4 podman ps -a --format json 2>/dev/null \
      | jq '[.[] | {
          name: ((.Names // [])[0] // ""),
          state: ((.State // "") | ascii_downcase),
          status: (.Status // ""),
          image: (.Image // ""),
          restarts: (.Restarts // 0),
          startedAt: (.StartedAt // 0),
          ports: ((.Ports // []) | map({
            host_ip: (.host_ip // "0.0.0.0"),
            host_port: (.host_port // 0),
            container_port: (.container_port // 0),
            protocol: (.protocol // "tcp")
          }))
        }]')
  fi
fi

[ -z "$list" ] && list="[]"
printf '{"runtime":"%s","daemon":%s,"containers":%s}' "$runtime" "$daemon" "$list"
