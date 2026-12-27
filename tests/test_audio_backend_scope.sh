#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/.."
for script in .package-scope.sh packaging/build-debs.sh packaging/reinstall-deb.sh packaging/install-deps-deb.sh; do
    bash -n "$script"
done
. ./.package-scope.sh
MOCK_PULSE=0
MOCK_ALSA=0
dpkg-query() {
    local package=${*: -1}
    case "$package" in
        librustyaxe-pulseaudio) ((MOCK_PULSE)) || return 1 ;;
        librustyaxe-alsa) ((MOCK_ALSA)) || return 1 ;;
        *) return 1 ;;
    esac
    printf '%s' 'install ok installed'
}
rrpk_scope_parse
[[ $RRPK_SCOPE == all && $RRPK_AUDIO_BACKENDS == both ]]
[[ -z $(rrpk_audio_build_profiles) ]]
rrpk_scope_parse --with-server --headless-audio
[[ $RRPK_AUDIO_BACKENDS == keep ]]
[[ $(rrpk_audio_build_profiles) == 'pkg.librustyaxe.no-pulse pkg.librustyaxe.no-alsa' ]]
rrpk_scope_parse --with-server --headless-audio --audio-backends=none
[[ $(rrpk_scope_profile) == 'pkg.rustyrig.server-only pkg.rustyrig.headless-audio' ]]
[[ $(rrpk_audio_build_profiles) == 'pkg.librustyaxe.no-pulse pkg.librustyaxe.no-alsa' ]]
rrpk_scope_parse --with-server --audio-backends=pulse
rrpk_audio_package_selected librustyaxe-pulseaudio
! rrpk_audio_package_selected librustyaxe-alsa
[[ $(rrpk_audio_build_profiles) == pkg.librustyaxe.no-alsa ]]
rrpk_scope_parse --with-server --audio-backends=alsa
rrpk_audio_package_selected librustyaxe-alsa
! rrpk_audio_package_selected librustyaxe-pulseaudio
[[ $(rrpk_audio_build_profiles) == pkg.librustyaxe.no-pulse ]]
rrpk_scope_parse --with-client --audio-backends=both
[[ -z $(rrpk_audio_build_profiles) ]]
rrpk_scope_parse --with-server --audio-backends=keep
MOCK_PULSE=1
[[ $(rrpk_audio_build_profiles) == pkg.librustyaxe.no-alsa ]]
MOCK_ALSA=1
[[ -z $(rrpk_audio_build_profiles) ]]
# Installing the second module later is additive: the old module must
# continue upgrading alongside librustyaxe1 (same-version Depends).
rrpk_scope_parse --with-server --audio-backends=alsa
[[ -z $(rrpk_audio_build_profiles) ]]
MOCK_ALSA=0
rrpk_scope_parse --with-server --audio-backends=pulse
# Only the requested Pulse backend is available; do not require ALSA.
[[ $(rrpk_audio_build_profiles) == pkg.librustyaxe.no-alsa ]]
rrpk_scope_parse --with-server --audio-backends=none
[[ $(rrpk_audio_build_profiles) == pkg.librustyaxe.no-alsa ]]
rrpk_scope_parse --with-server --audio-backends=keep
MOCK_ALSA=1
[[ -z $(rrpk_audio_build_profiles) ]]
MOCK_PULSE=0
[[ $(rrpk_audio_build_profiles) == pkg.librustyaxe.no-pulse ]]
if rrpk_scope_parse --all --headless-audio 2>/dev/null; then
    echo "FAIL: headless audio profile allowed with client build"
    exit 1
fi
if rrpk_scope_parse --audio-backends=invalid 2>/dev/null; then
    echo "FAIL: unknown audio backend selection accepted"
    exit 1
fi
echo "PASS: independent backend install choices, later upgrade, build profiles and shell syntax"
