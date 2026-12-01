# Kubernetes the Hard Way with Ansible

Docker Compose provides one control-plane container and two worker containers. Ansible installs the upstream Kubernetes components, generates certificates, configures containerd, and starts each component as a systemd service. The default bridge CNI uses a local bridge on each worker and static routes between workers. CoreDNS provides Kubernetes Service discovery.

The playbook follows the progression of [Kubernetes the Hard Way](https://github.com/kelseyhightower/kubernetes-the-hard-way). Start with [site.yml](site.yml) to see the bootstrap order, then open the tasks for the component you want to inspect.

## Start the lab

Use Apple Silicon macOS with Docker Desktop running Linux containers, Ansible, and `kubectl` within one minor version of Kubernetes 1.36. The node containers run privileged inside the Docker Desktop VM to support systemd, nested containers, and pod networking. Start with at least 4 CPUs, 6 GiB of memory, and 2 GiB of free space in Docker Desktop. The lab needs internet access for the base image, Ubuntu packages, binaries, and Kubernetes images. Kubelet permits the VM's swap while keeping swap disabled for pods, and uses a 256 MiB free-space floor on the shared VM disk.

From the repository root, create the SSH key if you haven't already set up the Nginx lab.

```sh
mkdir -p keys
test -f keys/id_ed25519 || ssh-keygen -t ed25519 -f keys/id_ed25519 -N ''
PUBKEY="$(cat keys/id_ed25519.pub)" docker compose -p ansible-kubernetes --profile kubernetes up -d --build
ansible-playbook ansible/playbooks/kubernetes/site.yml
kubectl --kubeconfig ansible/playbooks/kubernetes/.state/kubeconfig get nodes -o wide
kubectl --kubeconfig ansible/playbooks/kubernetes/.state/kubeconfig -n kube-system get pods
./ansible/playbooks/kubernetes/verify.sh
```

`verify.sh` starts two disposable pods on different workers. It checks direct pod traffic, source IP preservation, ClusterIP connectivity, Service DNS, and `kubectl exec`, `logs`, and `port-forward`. It removes the test namespace on exit.

The host API listens on `127.0.0.1:16443`. The admin kubeconfig contains credentials for this lab and lives in the ignored `ansible/playbooks/kubernetes/.state/` directory. The Docker network uses `172.30.240.0/24`, pods use `10.244.0.0/16`, and services use `10.96.0.0/16`. If the Docker network conflicts with an existing network, update the subnet and node addresses in both [docker-compose.yml](../../../docker-compose.yml) and [inventory.yml](../../inventory.yml) before creating the cluster. Containerd uses the native snapshotter for images inside the Docker node filesystem. CoreDNS forwards external queries to the resolvers in `coredns_upstreams` in [group_vars/all.yml](group_vars/all.yml).

## Use a different CNI

To start a fresh cluster for a CNI experiment, run these commands from the repository root. Bringing the Compose project down deletes its cluster data and workloads.

```sh
docker compose -p ansible-kubernetes --profile kubernetes down
PUBKEY="$(cat keys/id_ed25519.pub)" docker compose -p ansible-kubernetes --profile kubernetes up -d --build
ansible-playbook ansible/playbooks/kubernetes/site.yml -e lab_cni=none
kubectl --kubeconfig ansible/playbooks/kubernetes/.state/kubeconfig get nodes
```

Both workers register as `NotReady` until a CNI configures pod networking. CoreDNS is created and can start once networking is ready. Use the exported kubeconfig to install a CNI that supports privileged container nodes on the Docker Desktop Linux kernel. Kubernetes allocates a `/24` PodCIDR to each worker from `10.244.0.0/16`, and kube-proxy runs in iptables mode.

## Operate and reset

- Rerun `ansible-playbook ansible/playbooks/kubernetes/site.yml` to reconcile a default cluster. Pass `-e lab_cni=none` on reruns of a cluster created in that mode.
- Use `docker compose -p ansible-kubernetes --profile kubernetes restart` to restart the same nodes and keep cluster data and credentials. Use `docker compose -p ansible-kubernetes --profile kubernetes down` to delete the cluster. The next bootstrap overwrites the kubeconfig with the new cluster's credentials.
- Run `docker compose -p ansible-kubernetes --profile kubernetes ps` and `docker compose -p ansible-kubernetes --profile kubernetes logs` to diagnose a node that fails to start. Inspect components with `docker compose -p ansible-kubernetes --profile kubernetes exec control journalctl -u kube-apiserver -n 100` or `docker compose -p ansible-kubernetes --profile kubernetes exec worker-1 journalctl -u kubelet -u containerd -n 100`.
- From macOS, check `kubectl --kubeconfig ansible/playbooks/kubernetes/.state/kubeconfig get --raw='/readyz?verbose'` and `kubectl --kubeconfig ansible/playbooks/kubernetes/.state/kubeconfig get events -A`. On a worker, use `docker compose -p ansible-kubernetes --profile kubernetes exec worker-1 ip route` to inspect the bridge topology.
