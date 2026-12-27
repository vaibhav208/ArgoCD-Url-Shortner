#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $1 =~ ^[a-z0-9._-]+/[a-z0-9._-]+$ && $2 =~ ^[a-f0-9]{40}$ ]]
python3 - "$1" "$2" <<'PY'
from pathlib import Path
import re,sys,json
p=Path("overlays/dev/kustomization.yaml")
s=p.read_text()
s,n=re.subn(r"  - name: shortener/(\w+)\n(?:    newName: .*\n)?    newTag: .*",lambda m:f"  - name: shortener/{m[1]}\n    newName: ghcr.io/{sys.argv[1]}/{m[1]}\n    newTag: {json.dumps(sys.argv[2])}",s)
assert n==3
if 'patches:' not in s:
    s+='''patches:
  - target:
      kind: Deployment|Job
      name: api|worker|frontend|migrate
    patch: |-
      - op: replace
        path: /spec/template/spec/containers/0/imagePullPolicy
        value: IfNotPresent
  - target:
      kind: Deployment
      name: frontend
    patch: |-
      - op: replace
        path: /spec/template/spec/initContainers/0/imagePullPolicy
        value: IfNotPresent
      - op: replace
        path: /spec/template/spec/initContainers/1/imagePullPolicy
        value: IfNotPresent
'''
p.write_text(s)
PY
kubectl kustomize overlays/dev >/dev/null
