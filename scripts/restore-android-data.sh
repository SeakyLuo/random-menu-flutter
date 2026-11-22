#!/bin/zsh
set -euo pipefail
exec python3 -B "${0:A:h}/restore_android_data.py" "$@"
