# 🛠️ Ansible Lab with Docker Compose

## Quick start

Install [Docker Desktop](https://www.docker.com/products/docker-desktop/) and [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/index.html). Run the commands below from the repository root.

```sh
mkdir -p keys
test -f keys/id_ed25519 || ssh-keygen -t ed25519 -f keys/id_ed25519 -N ''
export PUBKEY="$(cat keys/id_ed25519.pub)"
```

### Nginx

```sh
docker compose --profile web up -d --build
ansible lab -m ping
ansible-playbook ansible/playbooks/web.yml
```

### Kubernetes

```sh
docker compose -p ansible-kubernetes --profile kubernetes up -d --build
ansible-playbook ansible/playbooks/kubernetes/site.yml
```

The profiles select the containers in the shared Compose file. The Kubernetes commands use their own Compose project so you can restart or reset either lab independently. See the [Kubernetes lab guide](ansible/playbooks/kubernetes/README.md) for smoke tests and CNI experiments.

## Introduction

This repository contains a simple laboratory to practice [Ansible](https://docs.ansible.com/) without needing real servers.  
The Nginx scenario provides a lightweight environment with:
	•	1 Ansible control node (your own machine, where you run ansible)
	•	2 managed nodes (Docker containers reachable via SSH)
	•	Iniitial playbooks to test connectivity and install a basic service (Nginx). You can build beyond these to practice.

## 📂 Repository Structure

```
ansible-lab/
├─ ansible.cfg # Shared Ansible configuration
├─ ansible/
│  ├─ inventory.yml # Shared inventory, grouped by role
│  └─ playbooks/
│     ├─ ping.yml
│     ├─ web.yml
│     └─ kubernetes/ # Kubernetes the Hard Way with Ansible
├─ docker/ # Shared build context for managed nodes
├─ docker-compose.yml # Web and Kubernetes profiles
├─ keys/ # SSH keypair for lab access
└─ README.md
```

## 🧪 Included Playbooks
	•	ping.yml → Checks basic Ansible connectivity.
	•	web.yml → Installs Nginx and ensures it’s running.
