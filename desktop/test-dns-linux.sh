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
for p in ip nmcli NetworkManager dbus-daemon dnsmasq mount; do command -v "$p" >/dev/null || { echo "FAIL: missing $p"; exit 1; }; done
# Private mounts contain every mutable daemon path; resolv.conf is deliberately untouched.
mount --make-rprivate /
mount -t sysfs -o ro,nosuid,nodev,noexec sysfs /sys
mount -t tmpfs -o mode=755,nosuid,nodev tmpfs /run
mount -t tmpfs -o mode=755,nosuid,nodev tmpfs /etc/NetworkManager
mount -t tmpfs -o mode=755,nosuid,nodev tmpfs /var/lib/NetworkManager
mkdir -p /run/dbus /run/NetworkManager /etc/NetworkManager/system-connections
# Give the test client a real DHCP lease inside the isolated network.
# Both ends of the virtual cable vanish on exit. Neither is bridged.
printf '[main]\nplugins=keyfile\ndns=none\nrc-manager=unmanaged\nno-auto-default=*\n[keyfile]\nunmanaged-devices=interface-name:tgf-lease\n[device-tgf]\nmatch-device=interface-name:tgf-dns-test\nmanaged=1\n' > /etc/NetworkManager/NetworkManager.conf
ip link set lo up
ip link add tgf-dns-test type veth peer name tgf-lease
ip address add 192.0.2.1/24 dev tgf-lease
ip link set tgf-lease up
ip link set tgf-dns-test up
dnsmasq --conf-file=/dev/null --port=0 --interface=tgf-lease --bind-interfaces --dhcp-range=192.0.2.10,192.0.2.20,255.255.255.0,5m --dhcp-option=3,192.0.2.1 --dhcp-option=6,192.0.2.1 --dhcp-leasefile=/run/leases --pid-file=/run/dnsmasq.pid
dbus-daemon --system --fork --nopidfile
NetworkManager --no-daemon --log-level INFO --config /etc/NetworkManager/NetworkManager.conf >/run/nm-test.log 2>&1 &
nm_pid=$!
trap 'kill "$nm_pid" 2>/dev/null || true' EXIT HUP INT TERM
export LC_ALL=C
ready=0
for i in 1 2 3 4 5 6 7 8 9 10; do if nmcli -t -f RUNNING general 2>/dev/null | grep -qx running; then ready=1; break; fi; sleep 1; done
[ "$ready" -eq 1 ] || { echo "FAIL: private NetworkManager not ready"; exit 1; }
nmcli connection add type ethernet ifname tgf-dns-test con-name tgf-dns-test connection.autoconnect no ipv4.method auto ipv4.dhcp-timeout 15 ipv4.may-fail no ipv6.method disabled >/dev/null
# veth pairs start as externally managed on some Ubuntu images.
nmcli device set tgf-dns-test managed yes
nmcli --wait 25 connection up tgf-dns-test ifname tgf-dns-test >/dev/null || { nmcli device status; tail -35 /run/nm-test.log; exit 1; }
ip route show default | grep -q 'dev tgf-dns-test'
export TGF_DNS_LIVE_TEST=1
[ -n "${TGF_DNS_TEST_BINARY:-}" ] && [ -x "$TGF_DNS_TEST_BINARY" ] || { echo "FAIL: precompiled DNS test binary missing"; exit 1; }
"$TGF_DNS_TEST_BINARY" -test.run '^TestNetworkManagerIsolatedLive$' -test.v -test.count=1
