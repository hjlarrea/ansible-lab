#!/bin/sh
set -eu

cd "$(dirname "$0")"
work_dir=$(mktemp -d)
namespace=
forward_pid=
kube() {
    kubectl --kubeconfig .state/kubeconfig "$@"
}
cleanup() {
    if [ -n "$forward_pid" ]; then
        kill "$forward_pid" 2>/dev/null || true
        wait "$forward_pid" 2>/dev/null || true
    fi
    rm -f "$work_dir/forward.log"
    rmdir "$work_dir"
    if [ -n "$namespace" ]; then
        kube delete namespace "$namespace" --wait=false
    fi
}
trap cleanup EXIT
trap 'exit 1' INT TERM

kube get --raw=/readyz >/dev/null
echo 'The API server is ready.'
namespace=$(kube create -f - -o jsonpath='{.metadata.name}' <<'YAML'
apiVersion: v1
kind: Namespace
metadata:
  generateName: lab-smoke-
YAML
)

kube -n "$namespace" apply -f - <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: web
  labels:
    app: web
spec:
  nodeSelector:
    kubernetes.io/hostname: worker-1
  containers:
    - name: http
      image: docker.io/library/busybox:1.37.0
      command: [sh, -ec]
      args:
        - |
          mkdir -p /www
          echo lab-ok > /www/index.html
          exec httpd -f -vv -p 8080 -h /www
      readinessProbe:
        httpGet: {path: /, port: 8080}
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  selector:
    app: web
  ports:
    - {port: 80, targetPort: 8080}
---
apiVersion: v1
kind: Pod
metadata:
  name: client
spec:
  nodeSelector:
    kubernetes.io/hostname: worker-2
  containers:
    - name: shell
      image: docker.io/library/busybox:1.37.0
      command: [sleep, "600"]
YAML

kube -n "$namespace" wait --for=condition=Ready pod/web pod/client --timeout=180s
web_ip=$(kube -n "$namespace" get pod web -o jsonpath='{.status.podIP}')
client_ip=$(kube -n "$namespace" get pod client -o jsonpath='{.status.podIP}')
service_ip=$(kube -n "$namespace" get service web -o jsonpath='{.spec.clusterIP}')
record=$(kube -n "$namespace" exec client -- wget -T 5 -qO- "http://$web_ip:8080")
test "$record" = lab-ok
web_log=$(kube -n "$namespace" logs web)
if ! printf '%s\n' "$web_log" | grep -F -e "$client_ip:" -e "[::ffff:$client_ip]:"; then
    printf 'Expected the HTTP server to see client IP %s. Server log:\n%s\n' "$client_ip" "$web_log" >&2
    exit 1
fi
echo 'Cross-worker pod traffic preserves the client IP.'

# DNS and service rules can take a few seconds to converge after endpoint readiness.
i=0
until kube -n "$namespace" exec client -- sh -ec '
    test "$(wget -T 5 -qO- "http://$1")" = lab-ok
    test "$(wget -T 5 -qO- http://web)" = lab-ok
' sh "$service_ip"; do
    i=$((i + 1))
    test "$i" -lt 10
    sleep 2
done
echo 'ClusterIP and Service DNS work across workers.'

kubectl --kubeconfig .state/kubeconfig -n "$namespace" \
    port-forward --address 127.0.0.1 pod/web :8080 >"$work_dir/forward.log" 2>&1 &
forward_pid=$!
i=0
while ! port=$(sed -n 's/^Forwarding from 127\.0\.0\.1:\([0-9]*\) -> 8080$/\1/p' "$work_dir/forward.log") || [ -z "$port" ]; do
    if ! kill -0 "$forward_pid" 2>/dev/null || [ "$i" -ge 20 ]; then
        cat "$work_dir/forward.log"
        exit 1
    fi
    i=$((i + 1))
    sleep 1
done
test "$(curl -fsS --max-time 5 "http://127.0.0.1:$port")" = lab-ok
echo 'kubectl exec, logs, and port-forward work.'
