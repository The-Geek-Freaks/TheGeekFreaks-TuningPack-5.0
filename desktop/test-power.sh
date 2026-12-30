#!/usr/bin/env bash
set -euo pipefail
# Only run this script in a disposable GitHub-hosted Ubuntu VM. It changes power profiles.
if [[ "${GITHUB_ACTIONS:-}" != "true" || "${RUNNER_ENVIRONMENT:-}" != "github-hosted" || "${RUNNER_OS:-}" != "Linux" ]]; then
  echo 'Refusing to alter power settings outside a GitHub-hosted Linux runner.' >&2
  exit 1
fi
if ! command -v go >/dev/null || ! command -v sudo >/dev/null; then
  echo 'Go and sudo are required.' >&2; exit 1
fi
sudo -n true
sudo -n apt-get install -y --no-install-recommends power-profiles-daemon
sudo -n systemctl start dbus
sudo -n systemctl start power-profiles-daemon
sudo -n systemctl is-active --quiet power-profiles-daemon
command -v powerprofilesctl >/dev/null
original="$(powerprofilesctl get)"
case "$original" in balanced|power-saver|performance) ;; *) echo 'Unknown original profile; no test started.' >&2; exit 1;; esac
restore() {
  if ! sudo -n powerprofilesctl set "$original"; then echo "RESTORE_FAILED $original" >&2; return 1; fi
  local actual; actual="$(powerprofilesctl get)" || return 1
  if [[ "$actual" != "$original" ]]; then echo "RESTORE_UNCONFIRMED expected=$original actual=$actual" >&2; return 1; fi
  echo "RESTORED initial=$original"
}
trap restore EXIT
echo "INITIAL_PROFILE $original"
echo 'PROFILE_INFORMATION follows. Placeholder drivers describe VM support and do not establish physical-device performance.'
powerprofilesctl list
# Compile without privileges. Only the opted-in system D-Bus round trip needs elevation.
go test -c -o "$RUNNER_TEMP/tgf-power.test" ./tuning
sudo -n env TGF_POWER_VM_TEST=1 "$RUNNER_TEMP/tgf-power.test" -test.run '^TestRealPowerProfileSession$' -test.v
