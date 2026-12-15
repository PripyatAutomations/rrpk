#!/usr/bin/env bash
# Decide whether rrserver needs first-install/site-identity debconf.
# Called before any APT transaction; never creates database or identities.
rrpk_server_needs_debconf() {
    local config=/etc/rustyrig/rrserver.site-local.cfg domain='' name=''
    # A fresh database requires an administrator password, independent of
    # whether an operator has already edited the site-local configuration.
    [[ -s /var/lib/rustyrig/db/master.db ]] || return 0
    [[ -r $config && -s /etc/rustyrig/rrserver.run-mode ]] || return 0
    local values
    values=$(awk '
        /^[[:space:]]*\[/ {
            section = ($0 ~ /^[[:space:]]*\[general\][[:space:]]*([;#].*)?$/)
            next
        }
        section {
            n=split($0,parts,"=")
            if (n<2) next
            key=parts[1]
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)
            value=substr($0,index($0,"=")+1)
            sub(/[[:space:]]*[#;].*$/, "", value)
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
            if (key=="domain") domain=value
            if (key=="station.name") name=value
        }
        END { printf "%s\n%s\n",domain,name }
    ' "$config") || return 0
    domain=${values%%$'\n'*}
    name=${values#*$'\n'}
    name=${name%%$'\n'*}
    case "$domain" in ''|camp.local) return 0 ;; esac
    case "$name" in ''|dsmiia00) return 0 ;; esac
    # Existing fully configured server: do not invent a new debconf session
    # just because the build's stdout is captured by tee.
    return 1
}
