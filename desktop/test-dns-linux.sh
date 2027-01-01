#!/bin/sh
# Opt-in only on a disposable GitHub-hosted Ubuntu runner. Never run on a workstation.
set -eu
if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ] || [ "${TGF_TEST_DNS_ISOLATED:-}" != 1 ]; then
 echo "SKIP: requires explicitly opted-in GitHub-hosted runner"; exit 77
fi
if [ "${TGF_DNS_IN_NAMESPACE:-}" != 1 ]; then
 [ "$(id -u)" -eq 0 ] || { echo "FAIL: root required to create namespaces"; exit 1; }
 oldns=$(readlink /proc/self/ns/net)
 export TGF_DNS_HOST_NS="$oldns" TGF_DNS_IN_NAMESPACE=1
 exec unshare --mount --net --pid --fork --mount-proc /bin/sh "$0"
fi
[ "$(readlink /proc/self/ns/net)" != "${TGF_DNS_HOST_NS:-}" ] || { echo "FAIL: network namespace is not isolated"; exit 1; }
[ "$(id -u)" -eq 0 ] || exit 1
for p in ip nmcli NetworkManager dbus-daemon mount; do command -v "$p" >/dev/null || { echo "FAIL: missing $p"; exit 1; }; done
# Private mounts contain every mutable daemon path; resolv.conf is deliberately untouched.
mount --make-rprivate /
mount -t tmpfs -o mode=755,nosuid,nodev tmpfs /run
mount -t tmpfs -o mode=755,nosuid,nodev tmpfs /etc/NetworkManager
mount -t tmpfs -o mode=755,nosuid,nodev tmpfs /var/lib/NetworkManager
mkdir -p /run/dbus /run/NetworkManager /etc/NetworkManager/system-connections
# Ubuntu excludes dummy devices in its distribution defaults. This namespace
# has a single test device, created and owned by our private daemon.
printf '[main]\nplugins=keyfile\ndns=none\nrc-manager=unmanaged\n[keyfile]\nunmanaged-devices=none\n[device-tgf]\nmatch-device=interface-name:tgf-dns-test\nmanaged=1\n' > /etc/NetworkManager/NetworkManager.conf
dbus-daemon --system --fork --nopidfile
NetworkManager --no-daemon --config /etc/NetworkManager/NetworkManager.conf >/dev/null 2>&1 &
nm_pid=$!
trap 'kill "$nm_pid" 2>/dev/null || true' EXIT HUP INT TERM
export LC_ALL=C
ready=0
for i in 1 2 3 4 5 6 7 8 9 10; do if nmcli -t -f RUNNING general 2>/dev/null | grep -qx running; then ready=1; break; fi; sleep 1; done
[ "$ready" -eq 1 ] || { echo "FAIL: private NetworkManager not ready"; exit 1; }
nmcli connection add type dummy ifname tgf-dns-test con-name tgf-dns-test connection.autoconnect no ipv4.method auto ipv4.addresses 192.0.2.2/24 ipv4.dhcp-timeout 4 ipv4.may-fail yes ipv6.method disabled >/dev/null
nmcli --wait 25 connection up tgf-dns-test >/dev/null || { nmcli device status; exit 1; }
ip route add default dev tgf-dns-test metric 42760
export TGF_DNS_LIVE_TEST=1
[ -n "${TGF_DNS_TEST_BINARY:-}" ] && [ -x "$TGF_DNS_TEST_BINARY" ] || { echo "FAIL: precompiled DNS test binary missing"; exit 1; }
"$TGF_DNS_TEST_BINARY" -test.run '^TestNetworkManagerIsolatedLive$' -test.v -test.count=1
