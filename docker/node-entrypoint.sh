#!/bin/sh
set -eu

test -f /sys/fs/cgroup/cgroup.controllers
mount -o remount,ro /sys
mount -o remount,rw /sys/fs/cgroup
mount --make-rshared /
ssh-keygen -A
exec /sbin/init
