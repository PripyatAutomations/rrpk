#!/usr/bin/env bash
# For disposable CI containers only. Never weaken the package's real password
# requirement or seed credentials on a developer's machine.
set +x
set -euo pipefail
[[ ${RRPK_CI_EPHEMERAL:-} == 1 && $EUID == 0 ]] || {
    echo 'CI preseeding requires RRPK_CI_EPHEMERAL=1 in a disposable root container' >&2
    exit 1
}
if [[ ! -e /usr/sbin/policy-rc.d ]]; then
    printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d
    chmod 755 /usr/sbin/policy-rc.d
fi
password=$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')
[[ ${#password} == 64 ]]
{
    printf 'rustyrig-server rustyrig-server/admin-password password %s\n' "$password"
    printf 'rustyrig-server rustyrig-server/enable-guest boolean false\n'
    printf 'rustyrig-server rustyrig-server/allow-remote-admin boolean false\n'
} | debconf-set-selections
unset password
echo 'Prepared disposable CI package installation (service startup disabled).'
