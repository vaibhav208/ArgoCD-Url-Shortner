#!/usr/bin/env bash
# Select a locally published version for dev. No registry credentials required.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ ${1:-} =~ ^[a-f0-9]{40}$ ]] || { echo "Expected a full app commit SHA" >&2; exit 1; }
python3 - "$1" <<'PY'
from pathlib import Path
import re,sys

path = Path("overlays/dev/kustomization.yaml")
def image(match):
    name = match[1]
    return (f"  - name: shortener/{name}\n"
            f"    newName: localhost:5001/shortener/{name}\n"
            f'    newTag: "{sys.argv[1]}"')
text, count = re.subn(r"  - name: shortener/(\w+)\n(?:    newName: .*\n)?    newTag: .*",
                      image, path.read_text())
if count != 3:
    raise ValueError("Expected three application images")
path.write_text(text)
PY
kubectl kustomize overlays/dev >/dev/null
