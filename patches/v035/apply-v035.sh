#!/usr/bin/env bash
# DSv4 boot-time patch set for stock vLLM v0.35.0 (DSPARK_VLLM_SERIES=035).
# The 0.25.2 hotfixes in ../ are fail-closed against Anemll 0.25.2 source and are
# NOT run in this mode. Fate of every 0.25 patch: docs/vllm-0.35-port.md.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
site="$(python3 -c "import vllm,os;print(os.path.dirname(vllm.__file__))")"
ver="$(python3 -c "import vllm;print(vllm.__version__)")"
case "$ver" in 0.35.*) ;; *) echo "FATAL: apply-v035.sh expects vLLM 0.35.x, got $ver" >&2; exit 1;; esac
echo "[v035] vLLM $ver at $site"
# GB10 IPC spin-wait (carried unchanged; anchors match 0.35).
if [ "${DSPARK_SKIP_SPIN_WAIT_HOTFIX:-0}" != "1" ]; then
  VLLM_ROOT="$site" bash "$here/../hotfix-gb10-spin-wait.sh"
fi
for p in "$here"/[0-9][0-9]-*.py; do
  [ -e "$p" ] || continue
  echo "[v035] applying $(basename "$p")"
  VLLM_SITE="$site" python3 "$p"
done
echo "[v035] patch set OK"
