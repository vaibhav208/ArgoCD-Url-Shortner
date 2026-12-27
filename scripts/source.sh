# Shared by bootstrap and lab exercises. Hosted Git is the default.
case "${GIT_SOURCE:-github}" in
  github) repo=$(awk '/repoURL:/ {print $NF;exit}' bootstrap/root.yaml) ;;
  local)
    ip=$(docker inspect -f '{{.NetworkSettings.Networks.kind.IPAddress}}' shortener-config-git)
    [[ "$ip" =~ ^[0-9.]+$ ]] || { echo "Local Git is unavailable" >&2; exit 1; }
    repo="git://$ip/config.git"
    ;;
  *) echo "GIT_SOURCE must be github or local" >&2; exit 1 ;;
esac
