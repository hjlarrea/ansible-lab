FROM ubuntu:24.04

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates conntrack curl ebtables ethtool iproute2 iptables jq \
      kmod openssh-server openssl python3 sudo systemd systemd-sysv util-linux \
 && rm -rf /var/lib/apt/lists/* \
 && useradd -m -s /bin/bash ansible \
 && echo 'ansible ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ansible \
 && chmod 0440 /etc/sudoers.d/ansible \
 && install -d -o ansible -g ansible -m 0700 /home/ansible/.ssh \
 && rm -f /etc/ssh/ssh_host_* \
 && systemctl enable ssh.service

ARG PUBKEY
RUN test -n "${PUBKEY}" \
 && printf '%s\n' "${PUBKEY}" > /home/ansible/.ssh/authorized_keys \
 && chown ansible:ansible /home/ansible/.ssh/authorized_keys \
 && chmod 0600 /home/ansible/.ssh/authorized_keys

COPY node-entrypoint.sh /usr/local/sbin/node-entrypoint
ENV container=docker
ENTRYPOINT ["/usr/local/sbin/node-entrypoint"]
