#!/usr/bin/env bash
# Boot an image with systemd as PID 1 and check that it can manage services.
#
# Usage: smoke-test.sh <image> <container-name>
#
# DOCKER_CGROUP_ARGS overrides the cgroup flags; the default matches the README
# quick start. The container is left behind on failure so the caller can collect
# diagnostics, and must be removed by the caller in every case.
set -euo pipefail

IMAGE="$1"
CONTAINER="$2"
read -r -a CGROUP_ARGS <<< "${DOCKER_CGROUP_ARGS:--v /sys/fs/cgroup:/sys/fs/cgroup:rw --cgroupns=host}"

docker run -d --name "$CONTAINER" --privileged "${CGROUP_ARGS[@]}" "$IMAGE" > /dev/null

DEADLINE=$(( $(date +%s) + 180 ))
STATE=""
while true; do
  if [ "$(date +%s)" -ge "$DEADLINE" ]; then
    echo "Timed out waiting for systemd; last state: ${STATE:-<none>}"
    exit 1
  fi
  if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER")" != "true" ]; then
    echo "Container exited before systemd finished booting."
    exit 1
  fi

  # An empty result means exec failed (systemd not ready yet); retry.
  STATE=$(timeout 60 docker exec "$CONTAINER" systemctl is-system-running --wait 2>/dev/null || true)
  echo "systemd state: ${STATE:-<none>}"

  case "$STATE" in
    running)
      break
      ;;
    degraded)
      echo "::warning::$IMAGE booted degraded"
      docker exec "$CONTAINER" systemctl --failed --no-pager || true
      break
      ;;
    ""|offline|initializing|starting)
      sleep 2
      ;;
    *)
      echo "Unexpected systemd state: $STATE"
      exit 1
      ;;
  esac
done

# Booting is not enough: install, start, query and stop a real unit.
docker exec -i "$CONTAINER" sh -eu << 'EOF'
printf '[Service]\nExecStart=/bin/sleep 300\n' > /etc/systemd/system/smoke.service
systemctl daemon-reload
systemctl start smoke.service
# Type=simple reports active before exec; give a failing command time to surface.
sleep 2
systemctl is-active smoke.service
systemctl stop smoke.service
if systemctl is-active --quiet smoke.service; then
  echo "smoke.service is still active after stop"
  exit 1
fi
EOF
echo "Smoke test passed"
