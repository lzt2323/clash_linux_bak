#!/usr/bin/env bash
set -euo pipefail

readonly PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly RUNTIME="${PROJECT_DIR}/scripts/mihomo_runtime.sh"

"$RUNTIME" stop
"$RUNTIME" start
