"""Check the running kind containers against the local registry by digest."""
import json
import subprocess
import sys
import urllib.request


def read(*args):
    return json.loads(subprocess.check_output(args))


def verify(pod, container):
    spec = pod["spec"]
    ref = next(c["image"] for c in spec["containers"] + spec.get("initContainers", [])
               if c["name"] == container["name"])
    if not ref.startswith("localhost:5001/shortener/"):
        raise RuntimeError(f"Unexpected image {ref}")
    name, tag = ref.split("/", 1)[1].rsplit(":", 1)
    node = pod["spec"]["nodeName"]
    image_id = container["imageID"]
    # The same content can also have a kind-import alias. Resolve the actual ID.
    status = read("docker", "exec", node, "crictl", "inspecti", ref)["status"]
    if image_id not in [status["id"], *status["repoDigests"]]:
        raise RuntimeError(f"Pod image differs from node image for {ref}")
    request = urllib.request.Request(
        f"http://127.0.0.1:5001/v2/{name}/manifests/{tag}",
        headers={"Accept": "application/vnd.oci.image.manifest.v1+json"})
    with urllib.request.urlopen(request, timeout=5) as response:
        digest = response.headers["Docker-Content-Digest"]
        expected = json.load(response)["config"]["digest"]
    if status["id"] != expected or f"localhost:5001/{name}@{digest}" not in status["repoDigests"]:
        raise RuntimeError(f"Content mismatch on {node} for {ref}")
    return ref, digest


for namespace in sys.argv[1:] or ["dev", "staging", "prod"]:
    pods = read("kubectl", "--context", "kind-gitops", "-n", namespace,
                "get", "pods", "-l", "app in (api,worker,frontend)", "-o", "json")
    found = set()
    for pod in pods["items"]:
        if pod["metadata"].get("deletionTimestamp"):
            continue
        status = pod["status"]
        for container in status.get("containerStatuses", []) + status.get("initContainerStatuses", []):
            if not container["ready"] and container["state"].get("terminated", {}).get("exitCode") != 0:
                raise RuntimeError(f"Container unavailable in {pod['metadata']['name']}")
            found.add(verify(pod, container))
    if len(found) != 3:
        raise RuntimeError(f"Expected three distinct images in {namespace}")
    for image, digest in sorted(found):
        print(namespace, image, digest)
