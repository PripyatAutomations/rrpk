# Shared package scope for all rrpk Debian helpers (source this file).
# Select the build's binary-package families; supporting SDKs and fwdsp
# remain shared dependencies in either mode.
rrpk_scope_parse() {
    local server=0 client=0
    if (($# == 0)); then
        RRPK_SCOPE=all
        return 0
    fi
    while (($#)); do
        case "$1" in
            --with-server) server=1 ;;
            --with-client) client=1 ;;
            --all) server=1; client=1 ;;
            -h|--help)
                printf 'Usage: %s [--all | --with-server | --with-client]\n' "${0##*/}"
                return 10 ;;
            *)
                printf 'Unknown option: %s\n' "$1" >&2
                printf 'Usage: %s [--all | --with-server | --with-client]\n' "${0##*/}" >&2
                return 2 ;;
        esac
        shift
    done
    if ((server && client)); then RRPK_SCOPE=all
    elif ((server)); then RRPK_SCOPE=server
    else RRPK_SCOPE=client
    fi
}
rrpk_scope_package() {
    local name=$1
    case "$name" in
        rustyrig-server|rustyrig-server-*) [[ "$RRPK_SCOPE" != client ]] ;;
        rustyrig-client|rustyrig-client-*|gmatrix) [[ "$RRPK_SCOPE" != server ]] ;;
        *) return 0 ;;  # shared SDKs, common, DSP, modems, bridge
    esac
}
rrpk_scope_profile() {
    case "$RRPK_SCOPE" in
        server) printf '%s' pkg.rustyrig.server-only ;;
        client) printf '%s' pkg.rustyrig.client-only ;;
    esac
}
