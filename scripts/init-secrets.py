"""Initialize empty namespaces only. Keep existing database passwords intact."""
from pathlib import Path
import secrets
import subprocess as sp

from rotate import run, seal


def initialize():
    client = ["kubeseal", "--context", "kind-gitops"]
    run(*client, "--fetch-cert")
    changes = {}
    for ns in ("dev", "staging", "prod"):
        directory = Path("overlays", ns)
        db, connection = directory / "postgres.yaml", directory / "connection.yaml"
        if all(b"kind: SealedSecret" in p.read_bytes() and
               sp.run([*client, "--validate"], input=p.read_bytes(),
                      stderr=sp.PIPE).returncode == 0 for p in (db, connection)):
            continue
        existing = run("kubectl", "--context", "kind-gitops", "-n", ns, "get",
                       "pvc,statefulsets,secrets", "-o", "name").splitlines()
        if any(item.startswith((b"persistentvolumeclaim/", b"statefulset.")) or
               item in (b"secret/postgres", b"secret/connection") for item in existing):
            raise SystemExit(f"{ns} has existing state. Restore its sealing key before setup.")
        password = secrets.token_hex(32)
        changes[db] = seal(ns, "postgres", dict(POSTGRES_DB="shortener",
                           POSTGRES_USER="app", POSTGRES_PASSWORD=password))
        changes[connection] = seal(ns, "connection", dict(
            DATABASE_URL=f"postgresql://app:{password}@db:5432/shortener"))

    if changes:
        for path, data in changes.items():
            path.write_bytes(data)
        sp.run(["git", "commit", "--only", "-m", "Seal credentials for this local cluster",
                "--", *changes], check=True)


if __name__ == "__main__":
    initialize()
