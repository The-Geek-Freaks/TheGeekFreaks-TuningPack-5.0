#!/bin/bash
set -euo pipefail
export TGF_ID="$1"
pkg="$2"
export APT_CONFIG=/old/apt.conf
version() { dpkg-query -W -f='${db:Status-Abbrev}${Version}' "$pkg" 2>/dev/null | sed -n 's/^ii //p' || :; }
step() {
  TGF_OPERATION="$1" /guest.test -test.run '^TestGuestPackage$' -test.v
}
if [[ -n "$(version)" ]]; then step remove; fi
[[ -z "$(version)" ]]
if ! step install; then
  apt-get -s --no-remove --no-install-recommends install "$pkg" 2>&1 | tail -15
  exit 1
fi
v1="$(version)"
[[ -n "$v1" ]]
echo "INSTALLED $v1"
export APT_CONFIG=/new/apt.conf
candidate="$(apt-cache policy "$pkg" | awk '/Candidate:/ {print $2}')"
echo "CANDIDATE $candidate"
outcome=1
if dpkg --compare-versions "$candidate" gt "$v1" && step update; then
  v2="$(version)"
  if dpkg --compare-versions "$v2" gt "$v1"; then
    echo "UPDATED $v2"
    outcome=0
  fi
else
  apt-get -s --no-remove --no-install-recommends --only-upgrade install "$pkg" 2>&1 | tail -15 || :
fi
step remove
[[ -z "$(version)" ]]
echo "REMOVED $pkg"
exit "$outcome"
