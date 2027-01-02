#!/usr/bin/env bash
# No network, APT, interactive terminal, or checkout required.
set -euo pipefail
cd "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export RRPK_CONFIG_FILE="$tmp/build.conf"
# An unconfigured local build must fail before selecting a package manager.
if env -u CI -u RRPK_CI_EPHEMERAL -u RRPK_ALLOW_UNCONFIGURED \
    RRPK_CONFIG_FILE="$RRPK_CONFIG_FILE" RRPK_PACKAGE_FAMILY=invalid \
    bash ./toolkit build >"$tmp/unconfigured.log" 2>&1; then
    echo 'Unconfigured toolkit build was accepted' >&2; exit 1
fi
grep -Fq './toolkit menuconfig' "$tmp/unconfigured.log"
if grep -Fq 'Unknown RRPK_PACKAGE_FAMILY' "$tmp/unconfigured.log"; then
    echo 'Toolkit reached the build dispatcher before requiring menuconfig' >&2; exit 1
fi
# The disposable CI container must bypass only the interactive prompt.
if RRPK_CI_EPHEMERAL=1 RRPK_CONFIG_FILE="$RRPK_CONFIG_FILE" \
    RRPK_PACKAGE_FAMILY=invalid bash ./toolkit build >"$tmp/ci.log" 2>&1; then
    echo 'Invalid CI package family was accepted' >&2; exit 1
fi
grep -Fq 'Unknown RRPK_PACKAGE_FAMILY' "$tmp/ci.log"
. .modules
. .package-scope.sh
rrpk_config_defaults
[[ $RRPK_CFG_MODEM_SSTV == 1 ]]
# Native LV2 must default ON, be distinct from GStreamer and participate in
# the stored build signature and Debian source profile.
[[ $RRPK_CFG_LV2DSP == 1 && $RRPK_CFG_FWDSP == 1 ]]
[[ " $(rrpk_config_profiles librustyrig) " != *' pkg.rustyrig.no-lv2 '* ]]
original_sig=$(rrpk_config_signature)
RRPK_CFG_LV2DSP=0
[[ " $(rrpk_config_profiles librustyrig) " == *' pkg.rustyrig.no-lv2 '* ]]
[[ $(rrpk_config_signature) != "$original_sig" ]]
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_LV2DSP == 0 && $RRPK_CFG_FWDSP == 1 ]]
grep -qx 'RRPK_CFG_LV2DSP=0' "$RRPK_CONFIG_FILE"
RRPK_CFG_LV2DSP=1
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_LV2DSP == 1 ]]
grep -Fq 'LV2DSP "Native LV2 DSP subprocess' packaging/menuconfig.sh
grep -Fq 'FWDSP "GStreamer DSP worker' packaging/menuconfig.sh
# sBitx is a saved OFF-by-default optional rrserver selection, supporting
# stock DE and V2+ boards (including V3). Selecting it enables GPIO SDKs.
grep -Fq 'SERVER_SBITX "Native sBitx DE / V2+' packaging/menuconfig.sh
grep -Fq '((RRPK_CFG_SERVER_SBITX)) && echo' packaging/menuconfig-setup.sh
rrpk_config_defaults
[[ $RRPK_CFG_SERVER_SBITX == 0 && $RRPK_CFG_SERVER_GPIO == 0 ]]
RRPK_CFG_SERVER_SBITX=1
[[ " $(rrpk_config_profiles rustyrig-rrserver) " == *' pkg.rustyrig.sbitx '* ]]
[[ " $(rrpk_config_profiles rustyrig-rrserver) " == *' pkg.rustyrig.gpio '* ]]
RRPK_CFG_SERVER_SBITX=0
[[ " $(rrpk_config_profiles rustyrig-rrserver) " != *' pkg.rustyrig.sbitx '* ]]
[[ " $(rrpk_config_profiles rustyrig-rrserver) " == *' pkg.rustyrig.no-gpio '* ]]

grep -Fq 'whiptail is optional. Continuing with plain-text configuration.' packaging/menuconfig.sh
! grep -Fq 'apt-get install -y --no-install-recommends whiptail' packaging/menuconfig.sh
! grep -Fq 'brew install newt' packaging/menuconfig.sh
# Target-specific pages/options are conditional, and machine tuning is last.
grep -Fq 'if ((RRPK_CFG_SERVER)); then' packaging/menuconfig.sh
grep -Fq 'if ((RRPK_CFG_CLIENT)); then' packaging/menuconfig.sh
grep -Fq 'if ((RRPK_CFG_CLIENT && RRPK_CFG_CLIENT_GTK)); then' packaging/menuconfig.sh
grep -Fq 'if ((RRPK_CFG_SERVER && RRPK_CFG_SERVER_HAMLIB)); then' packaging/menuconfig.sh
jobs_line=$(grep -n 'jobs_value=$(menu_numeric_setting' packaging/menuconfig.sh | cut -d: -f1)
optional_line=$(grep -n 'menu_checklist "Optional packages"' packaging/menuconfig.sh | cut -d: -f1)
[[ -n $jobs_line && -n $optional_line && $jobs_line -gt $optional_line ]]
# OPT_NOTIFY must be offered only for GTK client builds and forwarded
# through dpkg-buildpackage into the source package's inner make.
grep -Fq 'if ((RRPK_CFG_CLIENT && RRPK_CFG_CLIENT_GTK)); then' packaging/menuconfig.sh
grep -Fq 'optional_add OPT_NOTIFY' packaging/menuconfig.sh
grep -Fq 'export RRPK_OPT_NOTIFY="$RRPK_CFG_OPT_NOTIFY"' packaging/build-debs.sh
# Debian package boundaries: the LV2 binary and SDKs belong only to the
# selected native build profile, never to the GStreamer worker package.
grep -q 'liblilv-dev <!pkg.rustyrig.no-lv2>' src/librustyrig/debian/control 2>/dev/null || {
    # A focused rrpk test may run without source checkouts.
    [[ ! -f src/librustyrig/debian/control ]] || exit 1
}
if [[ -f src/librustyrig/debian/control ]]; then
    grep -q '^Package: rustyrig-lv2dspRRPK_CFG_SERVER=0
RRPK_CFG_CLIENT=1
RRPK_CFG_CLIENT_GTK=0
RRPK_CFG_CLIENT_RTLSDR=0
RRPK_CFG_PULSE=0
RRPK_CFG_ALSA=0
RRPK_CFG_BRIDGE=0
RRPK_CFG_MODEMS=0
RRPK_CFG_MODEMS_GPL3=0
RRPK_CFG_CALLSIGN=0
rrpk_config_save
# SSTV starts enabled in new configurations; existing saved OFF survives.
# Its third-party reference's license is undocumented, so avoid inventing
# a license label while showing all known licenses beside worker names.
grep -Fq 'modem_add MODEM_SSTV "SSTV decoder"' packaging/menuconfig.sh
grep -Fq 'modem_add MODEM_APRS "APRS / KISS (GPLv2)"' packaging/menuconfig.sh
grep -Fq 'modem_add GPL3_DOMINO "DominoEX (GPLv3+)"' packaging/menuconfig.sh
# Retired Node/WASM workers are absent from the menu, package profile
# and accepted config schema, including for saved legacy selections.
for worker in MT63 PSKR PSK8; do
    ! grep -Fq "modem_add GPL3_${worker} " packaging/menuconfig.sh
    ! rrpk_config_keys | grep -Fqx "GPL3_${worker}"
done
profile=$(rrpk_config_profiles rustyrig-modems-gpl3)
[[ " $profile " != *' pkg.rustyrig.gpl3.mt63 '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.pskr '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.psk8 '* ]]
# Existing operator config files may contain previously enabled optional
# Node/WASM flags. Accept them only as discarded legacy settings.
printf '%s\n' 'RRPK_CFG_GPL3_MT63=1' 'RRPK_CFG_GPL3_PSKR=1' \
    'RRPK_CFG_GPL3_PSK8=1' >> "$RRPK_CONFIG_FILE"
rrpk_config_load
rrpk_config_save
! grep -Eq '^RRPK_CFG_GPL3_(MT63|PSKR|PSK8)=' "$RRPK_CONFIG_FILE"
profile=$(rrpk_config_profiles rustyrig-modems-gpl3)
[[ " $profile " != *' pkg.rustyrig.gpl3.mt63 '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.pskr '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.psk8 '* ]]

grep -Fq 'modem_add MODEM_FMLINK "FMlink KISS RX (MIT' packaging/menuconfig.sh
if grep -Fq 'SSTV (upstream license required)' packaging/menuconfig.sh; then
    echo 'Obsolete SSTV license-required menu label survived' >&2; exit 1
fi
if grep -Fq 'menu_checklist "GPLv3 modem workers"' packaging/menuconfig.sh; then
    echo 'GPLv3 workers still have a separate page' >&2; exit 1
fi
RRPK_CFG_MODEM_SSTV=0
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_MODEM_SSTV == 0 ]]
RRPK_CFG_MODEM_SSTV=1
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_MODEM_SSTV == 1 ]]
# The config is data; it must not execute arbitrary shell content.
grep -qx 'RRPK_CFG_CLIENT_GTK=0' "$RRPK_CONFIG_FILE"
rrpk_config_load
[[ $RRPK_CFG_CLIENT_GTK == 0 && $RRPK_CFG_SERVER == 0 ]]
rrpk_scope_parse
[[ $RRPK_SCOPE == client && $RRPK_AUDIO_BACKENDS == none ]]
fingerprint=$(rrpk_config_signature)
RRPK_CFG_CLIENT_GTK=1
[[ $(rrpk_config_signature) != "$fingerprint" ]]
RRPK_CFG_CLIENT_GTK=0
mapfile -t sources < <(rrpk_selected_sources)
[[ " ${sources[*]} " == *' rustyrig-client '* ]]
[[ " ${sources[*]} " != *' rustyrig-rrserver '* ]]
[[ " ${sources[*]} " != *' rustyrig-rrbridge '* ]]
[[ " ${sources[*]} " != *' rustyrig-modems '* ]]
[[ " ${sources[*]} " != *' rustyrig-modems-gpl3 '* ]]
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-gtk '* ]]
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_CLIENT_CODECS=0
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-codecs '* ]]
RRPK_CFG_CLIENT_CODECS=1
[[ " $(rrpk_module_build_profiles rustyrig-client) " != *' pkg.rustyrig.no-codecs '* ]]
# RTL-SDR hardware SDK follows the optional bridge subprocess, not core.
RRPK_CFG_BRIDGE=1
RRPK_CFG_SERVER_RTLSDR=0
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " == *' pkg.rustyrig.no-rtlsdr '* ]]
# A disabled server's saved RTL flag must not force USB DSP into a
# client-only build that does not use an RTL-SDR.
RRPK_CFG_SERVER_RTLSDR=1
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " == *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_SERVER=1
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " != *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_SERVER=0
RRPK_CFG_SERVER_UDEV=0
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " == *' pkg.rustyrig.no-udev '* ]]
RRPK_CFG_SERVER_UDEV=1
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " != *' pkg.rustyrig.no-udev '* ]]
RRPK_CFG_HTTP_CURL=0
[[ " $(rrpk_module_build_profiles librustyaxe) " == *' pkg.librustyaxe.no-http-curl '* ]]
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_HTTP_CURL == 0 ]]
RRPK_CFG_HTTP_CURL=1
[[ " $(rrpk_module_build_profiles librustyaxe) " != *' pkg.librustyaxe.no-http-curl '* ]]
RRPK_CFG_SERVER_HTTP=0
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " == *' pkg.rustyrig.no-http-helpers '* ]]
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_SERVER_HTTP == 0 ]]
RRPK_CFG_SERVER_HTTP=1
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " != *' pkg.rustyrig.no-http-helpers '* ]]
RRPK_CFG_BRIDGE=0
# Command-line build scopes win over a saved target selection.
rrpk_scope_parse --with-server
[[ $RRPK_SCOPE == server ]]
rrpk_selected_build_modules | grep -qx rustyrig-rrserver
[[ " $(rrpk_module_build_profiles librustyaxe) " == *' pkg.librustyaxe.noui '* ]]
rrpk_scope_parse --with-server --with-client
[[ $RRPK_SCOPE == all ]]
# The user cannot accidentally create an empty or imaginary firmware build.
rrpk_config_load
RRPK_CFG_ESP32=1
if rrpk_config_save >/dev/null 2>&1; then
    echo 'ESP32 without a toolchain was accepted' >&2; exit 1
fi
RRPK_CFG_ESP32=0
# Permit future v2.0 planning, but fail fast for current FWDSP-less builds.
RRPK_CFG_FWDSP=0
rrpk_config_save
if rrpk_config_require_buildable >"$tmp/fwdsp-error" 2>&1; then
    echo 'FWDSP-less v1 build was silently accepted' >&2; exit 1
fi
grep -Fq 'Run ./toolkit menuconfig' "$tmp/fwdsp-error"
grep -qx 'RRPK_CFG_FWDSP=0' "$RRPK_CONFIG_FILE"
RRPK_CFG_FWDSP=1
RRPK_CFG_CLIENT=0
if rrpk_config_validate >/dev/null 2>&1; then
    echo 'Empty target selection was accepted' >&2; exit 1
fi
printf 'RRPK_CFG_CLIENT=1\nINVALID_COMMAND=$(touch %s)\n' "$tmp/owned" > "$RRPK_CONFIG_FILE"
if rrpk_config_load >/dev/null 2>&1; then
    echo 'Unrecognized config key was accepted' >&2; exit 1
fi
test ! -e "$tmp/owned"
for file in .modules .package-scope.sh packaging/build-config.sh packaging/menuconfig.sh \
    packaging/install-deps-deb.sh packaging/build-debs.sh toolkit; do
    bash -n "$file"
done
echo 'PASS: rrpk saved build features, scope precedence, source plans, profiles and syntax'
 src/librustyrig/debian/control
    grep -q '^Build-Profiles: <!pkg.rustyrig.no-lv2>RRPK_CFG_SERVER=0
RRPK_CFG_CLIENT=1
RRPK_CFG_CLIENT_GTK=0
RRPK_CFG_CLIENT_RTLSDR=0
RRPK_CFG_PULSE=0
RRPK_CFG_ALSA=0
RRPK_CFG_BRIDGE=0
RRPK_CFG_MODEMS=0
RRPK_CFG_MODEMS_GPL3=0
RRPK_CFG_CALLSIGN=0
rrpk_config_save
# SSTV starts enabled in new configurations; existing saved OFF survives.
# Its third-party reference's license is undocumented, so avoid inventing
# a license label while showing all known licenses beside worker names.
grep -Fq 'modem_add MODEM_SSTV "SSTV decoder"' packaging/menuconfig.sh
grep -Fq 'modem_add MODEM_APRS "APRS / KISS (GPLv2)"' packaging/menuconfig.sh
grep -Fq 'modem_add GPL3_DOMINO "DominoEX (GPLv3+)"' packaging/menuconfig.sh
# Retired Node/WASM workers are absent from the menu, package profile
# and accepted config schema, including for saved legacy selections.
for worker in MT63 PSKR PSK8; do
    ! grep -Fq "modem_add GPL3_${worker} " packaging/menuconfig.sh
    ! rrpk_config_keys | grep -Fqx "GPL3_${worker}"
done
profile=$(rrpk_config_profiles rustyrig-modems-gpl3)
[[ " $profile " != *' pkg.rustyrig.gpl3.mt63 '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.pskr '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.psk8 '* ]]
# Existing operator config files may contain previously enabled optional
# Node/WASM flags. Accept them only as discarded legacy settings.
printf '%s\n' 'RRPK_CFG_GPL3_MT63=1' 'RRPK_CFG_GPL3_PSKR=1' \
    'RRPK_CFG_GPL3_PSK8=1' >> "$RRPK_CONFIG_FILE"
rrpk_config_load
rrpk_config_save
! grep -Eq '^RRPK_CFG_GPL3_(MT63|PSKR|PSK8)=' "$RRPK_CONFIG_FILE"
profile=$(rrpk_config_profiles rustyrig-modems-gpl3)
[[ " $profile " != *' pkg.rustyrig.gpl3.mt63 '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.pskr '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.psk8 '* ]]

grep -Fq 'modem_add MODEM_FMLINK "FMlink KISS RX (MIT' packaging/menuconfig.sh
if grep -Fq 'SSTV (upstream license required)' packaging/menuconfig.sh; then
    echo 'Obsolete SSTV license-required menu label survived' >&2; exit 1
fi
if grep -Fq 'menu_checklist "GPLv3 modem workers"' packaging/menuconfig.sh; then
    echo 'GPLv3 workers still have a separate page' >&2; exit 1
fi
RRPK_CFG_MODEM_SSTV=0
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_MODEM_SSTV == 0 ]]
RRPK_CFG_MODEM_SSTV=1
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_MODEM_SSTV == 1 ]]
# The config is data; it must not execute arbitrary shell content.
grep -qx 'RRPK_CFG_CLIENT_GTK=0' "$RRPK_CONFIG_FILE"
rrpk_config_load
[[ $RRPK_CFG_CLIENT_GTK == 0 && $RRPK_CFG_SERVER == 0 ]]
rrpk_scope_parse
[[ $RRPK_SCOPE == client && $RRPK_AUDIO_BACKENDS == none ]]
fingerprint=$(rrpk_config_signature)
RRPK_CFG_CLIENT_GTK=1
[[ $(rrpk_config_signature) != "$fingerprint" ]]
RRPK_CFG_CLIENT_GTK=0
mapfile -t sources < <(rrpk_selected_sources)
[[ " ${sources[*]} " == *' rustyrig-client '* ]]
[[ " ${sources[*]} " != *' rustyrig-rrserver '* ]]
[[ " ${sources[*]} " != *' rustyrig-rrbridge '* ]]
[[ " ${sources[*]} " != *' rustyrig-modems '* ]]
[[ " ${sources[*]} " != *' rustyrig-modems-gpl3 '* ]]
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-gtk '* ]]
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_CLIENT_CODECS=0
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-codecs '* ]]
RRPK_CFG_CLIENT_CODECS=1
[[ " $(rrpk_module_build_profiles rustyrig-client) " != *' pkg.rustyrig.no-codecs '* ]]
# RTL-SDR hardware SDK follows the optional bridge subprocess, not core.
RRPK_CFG_BRIDGE=1
RRPK_CFG_SERVER_RTLSDR=0
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " == *' pkg.rustyrig.no-rtlsdr '* ]]
# A disabled server's saved RTL flag must not force USB DSP into a
# client-only build that does not use an RTL-SDR.
RRPK_CFG_SERVER_RTLSDR=1
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " == *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_SERVER=1
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " != *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_SERVER=0
RRPK_CFG_SERVER_UDEV=0
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " == *' pkg.rustyrig.no-udev '* ]]
RRPK_CFG_SERVER_UDEV=1
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " != *' pkg.rustyrig.no-udev '* ]]
RRPK_CFG_HTTP_CURL=0
[[ " $(rrpk_module_build_profiles librustyaxe) " == *' pkg.librustyaxe.no-http-curl '* ]]
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_HTTP_CURL == 0 ]]
RRPK_CFG_HTTP_CURL=1
[[ " $(rrpk_module_build_profiles librustyaxe) " != *' pkg.librustyaxe.no-http-curl '* ]]
RRPK_CFG_SERVER_HTTP=0
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " == *' pkg.rustyrig.no-http-helpers '* ]]
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_SERVER_HTTP == 0 ]]
RRPK_CFG_SERVER_HTTP=1
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " != *' pkg.rustyrig.no-http-helpers '* ]]
RRPK_CFG_BRIDGE=0
# Command-line build scopes win over a saved target selection.
rrpk_scope_parse --with-server
[[ $RRPK_SCOPE == server ]]
rrpk_selected_build_modules | grep -qx rustyrig-rrserver
[[ " $(rrpk_module_build_profiles librustyaxe) " == *' pkg.librustyaxe.noui '* ]]
rrpk_scope_parse --with-server --with-client
[[ $RRPK_SCOPE == all ]]
# The user cannot accidentally create an empty or imaginary firmware build.
rrpk_config_load
RRPK_CFG_ESP32=1
if rrpk_config_save >/dev/null 2>&1; then
    echo 'ESP32 without a toolchain was accepted' >&2; exit 1
fi
RRPK_CFG_ESP32=0
# Permit future v2.0 planning, but fail fast for current FWDSP-less builds.
RRPK_CFG_FWDSP=0
rrpk_config_save
if rrpk_config_require_buildable >"$tmp/fwdsp-error" 2>&1; then
    echo 'FWDSP-less v1 build was silently accepted' >&2; exit 1
fi
grep -Fq 'Run ./toolkit menuconfig' "$tmp/fwdsp-error"
grep -qx 'RRPK_CFG_FWDSP=0' "$RRPK_CONFIG_FILE"
RRPK_CFG_FWDSP=1
RRPK_CFG_CLIENT=0
if rrpk_config_validate >/dev/null 2>&1; then
    echo 'Empty target selection was accepted' >&2; exit 1
fi
printf 'RRPK_CFG_CLIENT=1\nINVALID_COMMAND=$(touch %s)\n' "$tmp/owned" > "$RRPK_CONFIG_FILE"
if rrpk_config_load >/dev/null 2>&1; then
    echo 'Unrecognized config key was accepted' >&2; exit 1
fi
test ! -e "$tmp/owned"
for file in .modules .package-scope.sh packaging/build-config.sh packaging/menuconfig.sh \
    packaging/install-deps-deb.sh packaging/build-debs.sh toolkit; do
    bash -n "$file"
done
echo 'PASS: rrpk saved build features, scope precedence, source plans, profiles and syntax'
 src/librustyrig/debian/control
    ! grep -q rrlv2dsp src/librustyrig/debian/rustyrig-fwdsp.install
    grep -qx 'usr/libexec/rustyrig/rrlv2dsp' src/librustyrig/debian/rustyrig-lv2dsp.install
fi
RRPK_CFG_SERVER=0
RRPK_CFG_CLIENT=1
RRPK_CFG_CLIENT_GTK=0
RRPK_CFG_CLIENT_RTLSDR=0
RRPK_CFG_PULSE=0
RRPK_CFG_ALSA=0
RRPK_CFG_BRIDGE=0
RRPK_CFG_MODEMS=0
RRPK_CFG_MODEMS_GPL3=0
RRPK_CFG_CALLSIGN=0
rrpk_config_save
# SSTV starts enabled in new configurations; existing saved OFF survives.
# Its third-party reference's license is undocumented, so avoid inventing
# a license label while showing all known licenses beside worker names.
grep -Fq 'modem_add MODEM_SSTV "SSTV decoder"' packaging/menuconfig.sh
grep -Fq 'modem_add MODEM_APRS "APRS / KISS (GPLv2)"' packaging/menuconfig.sh
grep -Fq 'modem_add GPL3_DOMINO "DominoEX (GPLv3+)"' packaging/menuconfig.sh
# Retired Node/WASM workers are absent from the menu, package profile
# and accepted config schema, including for saved legacy selections.
for worker in MT63 PSKR PSK8; do
    ! grep -Fq "modem_add GPL3_${worker} " packaging/menuconfig.sh
    ! rrpk_config_keys | grep -Fqx "GPL3_${worker}"
done
profile=$(rrpk_config_profiles rustyrig-modems-gpl3)
[[ " $profile " != *' pkg.rustyrig.gpl3.mt63 '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.pskr '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.psk8 '* ]]
# Existing operator config files may contain previously enabled optional
# Node/WASM flags. Accept them only as discarded legacy settings.
printf '%s\n' 'RRPK_CFG_GPL3_MT63=1' 'RRPK_CFG_GPL3_PSKR=1' \
    'RRPK_CFG_GPL3_PSK8=1' >> "$RRPK_CONFIG_FILE"
rrpk_config_load
rrpk_config_save
! grep -Eq '^RRPK_CFG_GPL3_(MT63|PSKR|PSK8)=' "$RRPK_CONFIG_FILE"
profile=$(rrpk_config_profiles rustyrig-modems-gpl3)
[[ " $profile " != *' pkg.rustyrig.gpl3.mt63 '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.pskr '* ]]
[[ " $profile " != *' pkg.rustyrig.gpl3.psk8 '* ]]

grep -Fq 'modem_add MODEM_FMLINK "FMlink KISS RX (MIT' packaging/menuconfig.sh
if grep -Fq 'SSTV (upstream license required)' packaging/menuconfig.sh; then
    echo 'Obsolete SSTV license-required menu label survived' >&2; exit 1
fi
if grep -Fq 'menu_checklist "GPLv3 modem workers"' packaging/menuconfig.sh; then
    echo 'GPLv3 workers still have a separate page' >&2; exit 1
fi
RRPK_CFG_MODEM_SSTV=0
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_MODEM_SSTV == 0 ]]
RRPK_CFG_MODEM_SSTV=1
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_MODEM_SSTV == 1 ]]
# The config is data; it must not execute arbitrary shell content.
grep -qx 'RRPK_CFG_CLIENT_GTK=0' "$RRPK_CONFIG_FILE"
rrpk_config_load
[[ $RRPK_CFG_CLIENT_GTK == 0 && $RRPK_CFG_SERVER == 0 ]]
rrpk_scope_parse
[[ $RRPK_SCOPE == client && $RRPK_AUDIO_BACKENDS == none ]]
fingerprint=$(rrpk_config_signature)
RRPK_CFG_CLIENT_GTK=1
[[ $(rrpk_config_signature) != "$fingerprint" ]]
RRPK_CFG_CLIENT_GTK=0
mapfile -t sources < <(rrpk_selected_sources)
[[ " ${sources[*]} " == *' rustyrig-client '* ]]
[[ " ${sources[*]} " != *' rustyrig-rrserver '* ]]
[[ " ${sources[*]} " != *' rustyrig-rrbridge '* ]]
[[ " ${sources[*]} " != *' rustyrig-modems '* ]]
[[ " ${sources[*]} " != *' rustyrig-modems-gpl3 '* ]]
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-gtk '* ]]
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_CLIENT_CODECS=0
[[ " $(rrpk_module_build_profiles rustyrig-client) " == *' pkg.rustyrig.no-codecs '* ]]
RRPK_CFG_CLIENT_CODECS=1
[[ " $(rrpk_module_build_profiles rustyrig-client) " != *' pkg.rustyrig.no-codecs '* ]]
# RTL-SDR hardware SDK follows the optional bridge subprocess, not core.
RRPK_CFG_BRIDGE=1
RRPK_CFG_SERVER_RTLSDR=0
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " == *' pkg.rustyrig.no-rtlsdr '* ]]
# A disabled server's saved RTL flag must not force USB DSP into a
# client-only build that does not use an RTL-SDR.
RRPK_CFG_SERVER_RTLSDR=1
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " == *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_SERVER=1
[[ " $(rrpk_module_build_profiles rustyrig-rrbridge) " != *' pkg.rustyrig.no-rtlsdr '* ]]
RRPK_CFG_SERVER=0
RRPK_CFG_SERVER_UDEV=0
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " == *' pkg.rustyrig.no-udev '* ]]
RRPK_CFG_SERVER_UDEV=1
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " != *' pkg.rustyrig.no-udev '* ]]
RRPK_CFG_HTTP_CURL=0
[[ " $(rrpk_module_build_profiles librustyaxe) " == *' pkg.librustyaxe.no-http-curl '* ]]
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_HTTP_CURL == 0 ]]
RRPK_CFG_HTTP_CURL=1
[[ " $(rrpk_module_build_profiles librustyaxe) " != *' pkg.librustyaxe.no-http-curl '* ]]
RRPK_CFG_SERVER_HTTP=0
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " == *' pkg.rustyrig.no-http-helpers '* ]]
rrpk_config_save
rrpk_config_load
[[ $RRPK_CFG_SERVER_HTTP == 0 ]]
RRPK_CFG_SERVER_HTTP=1
[[ " $(rrpk_module_build_profiles rustyrig-rrserver) " != *' pkg.rustyrig.no-http-helpers '* ]]
RRPK_CFG_BRIDGE=0
# Command-line build scopes win over a saved target selection.
rrpk_scope_parse --with-server
[[ $RRPK_SCOPE == server ]]
rrpk_selected_build_modules | grep -qx rustyrig-rrserver
[[ " $(rrpk_module_build_profiles librustyaxe) " == *' pkg.librustyaxe.noui '* ]]
rrpk_scope_parse --with-server --with-client
[[ $RRPK_SCOPE == all ]]
# The user cannot accidentally create an empty or imaginary firmware build.
rrpk_config_load
RRPK_CFG_ESP32=1
if rrpk_config_save >/dev/null 2>&1; then
    echo 'ESP32 without a toolchain was accepted' >&2; exit 1
fi
RRPK_CFG_ESP32=0
# Permit future v2.0 planning, but fail fast for current FWDSP-less builds.
RRPK_CFG_FWDSP=0
rrpk_config_save
if rrpk_config_require_buildable >"$tmp/fwdsp-error" 2>&1; then
    echo 'FWDSP-less v1 build was silently accepted' >&2; exit 1
fi
grep -Fq 'Run ./toolkit menuconfig' "$tmp/fwdsp-error"
grep -qx 'RRPK_CFG_FWDSP=0' "$RRPK_CONFIG_FILE"
RRPK_CFG_FWDSP=1
RRPK_CFG_CLIENT=0
if rrpk_config_validate >/dev/null 2>&1; then
    echo 'Empty target selection was accepted' >&2; exit 1
fi
printf 'RRPK_CFG_CLIENT=1\nINVALID_COMMAND=$(touch %s)\n' "$tmp/owned" > "$RRPK_CONFIG_FILE"
if rrpk_config_load >/dev/null 2>&1; then
    echo 'Unrecognized config key was accepted' >&2; exit 1
fi
test ! -e "$tmp/owned"
for file in .modules .package-scope.sh packaging/build-config.sh packaging/menuconfig.sh \
    packaging/install-deps-deb.sh packaging/build-debs.sh toolkit; do
    bash -n "$file"
done
echo 'PASS: rrpk saved build features, scope precedence, source plans, profiles and syntax'
