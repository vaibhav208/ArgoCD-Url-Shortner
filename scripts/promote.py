"""Promote the three images, preserving destination resources and namespace."""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "overlays"
target = sys.argv[1]
source = {"staging": "dev", "prod": "staging"}[target]
images = re.compile(r'(?m)^images:\n(?:  .+\n)+')


def overlay(env):
    return root / env / "kustomization.yaml"


src = overlay(source).read_text()
dst = overlay(target).read_text()
block = images.search(src).group()
if sorted(re.findall(r"name: shortener/(\w+)", block)) != ["api", "frontend", "worker"]:
    raise ValueError("Expected all three app images")
updated, count = images.subn(block, dst)
assert count == 1
overlay(target).write_text(updated)
print(source, "->", target, block)
