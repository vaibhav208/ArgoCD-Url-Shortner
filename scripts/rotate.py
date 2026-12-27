"""Rotate local lab passwords. Run with both clusters online, from config root."""
from pathlib import Path
import json
import base64
import time
import secrets
import subprocess as sp
import tempfile


def run(*args, data=None):
    return sp.run(args, input=data, stdout=sp.PIPE, check=True).stdout


def seal(ns, name, values):
    doc = dict(apiVersion="v1", kind="Secret", metadata=dict(name=name, namespace=ns),
               stringData=values)
    cmd = ["kubeseal", "--context", "kind-gitops"]
    output = run(*cmd, "--format", "yaml", data=json.dumps(doc).encode())
    run(*cmd, "--validate", data=output)
    return output


def change(k, password):
    # psql encrypts the password before sending the ALTER ROLE statement.
    run(*k, "exec", "-i", "db-0", "--", "psql", "-X", "-v", "ON_ERROR_STOP=1",
        "-U", "app", "-d", "shortener", "-c", r"\password app",
        data=((password + "\n") * 2).encode())


def rotate(ns, dr):
    clients = [["kubectl", "--context", "kind-gitops", "-n", ns]]
    if ns == "staging":
        clients.append(["kubectl", "--kubeconfig", dr, "-n", ns])
    for client in clients:
        source = run(*client[:-2], "-n", "argocd", "get", "app", "shortener-" + ns,
                     "-o", "jsonpath={.spec.source.repoURL}")
        if not source.startswith(b"git://"):
            raise RuntimeError("This offline rotation drill requires local Git in both labs")
    password = secrets.token_hex(32)
    path = Path("overlays") / ns
    db = seal(ns, "postgres", dict(POSTGRES_DB="shortener", POSTGRES_USER="app",
                                    POSTGRES_PASSWORD=password))
    connection = seal(ns, "connection", dict(
        DATABASE_URL=f"postgresql://app:{password}@db:5432/shortener"))
    for client in clients:
        run(*client, "get", "pod", "db-0")
    (path / "postgres.yaml").write_bytes(db)
    (path / "connection.yaml").write_bytes(connection)
    run("kubectl", "apply", "--context", "kind-gitops", "--dry-run=server", "-k", path)
    run("git", "add", path / "postgres.yaml", path / "connection.yaml")
    run("git", "commit", "--only", "-m", f"Rotate sealed credentials for {ns}",
        path / "postgres.yaml", path / "connection.yaml")
    for client in clients:
        cluster = client[:-2]
        run(*cluster, "-n", "argocd", "annotate", "app", "shortener-" + ns,
            "argocd.argoproj.io/refresh=hard", "--overwrite")
        for _ in range(60):
            value = run(*client, "get", "secret", "postgres", "-o",
                        "jsonpath={.data.POSTGRES_PASSWORD}")
            url = run(*client, "get", "secret", "connection", "-o",
                      "jsonpath={.data.DATABASE_URL}")
            if base64.b64decode(value) == password.encode() and password.encode() in base64.b64decode(url):
                break
            time.sleep(2)
        else:
            raise RuntimeError("Sealed credentials have not reconciled")
        change(client, password)
        run(*client, "rollout", "restart", "deployment/api", "deployment/worker")
        for service in ["api", "worker"]:
            run(*client, "rollout", "status", "deployment/" + service, "--timeout=150s")
    sp.run(["bash", "scripts/check.sh", ns], check=True)


if __name__ == "__main__":
    with tempfile.NamedTemporaryFile() as dr:
        dr.write(run("kind", "get", "kubeconfig", "--name", "shortener-dr"))
        dr.flush()
        for namespace in ["dev", "staging", "prod"]:
            rotate(namespace, dr.name)
