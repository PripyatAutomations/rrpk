#!/usr/bin/env bash
# Install only the external Build-Depends for the actual rrpk source plan.
# Debian's dependency parser handles version constraints and build profiles.
set -euo pipefail
cd "$(dirname -- "$0")/.."
. .modules
. .package-scope.sh
. packaging/report.sh
show_only=0
list_missing=0
args=()
for arg in "$@"; do
    case "$arg" in
        --list|--dry-run) show_only=1 ;;
        --list-missing) show_only=1; list_missing=1 ;;
        *) args+=("$arg") ;;
    esac
done
if ((!list_missing)); then rrpk_report_begin 'DEPENDENCY INSTALL'; fi
rrpk_scope_parse "${args[@]}" || { rc=$?; [[ $rc == 10 ]] && exit 0; exit "$rc"; }
rrpk_config_require_buildable || exit $?
# dpkg-dev/libdpkg-perl is needed to parse real Debian relationships.
# Minimal CI containers do not ship it. Bootstrap that one package before
# evaluating other dependencies; do not reinstall the old common SDK list.
if ! perl -MDpkg::Control -MDpkg::Deps -MDpkg::Arch -e 1 >/dev/null 2>&1; then
    if ((list_missing)); then
        echo "dpkg-dev is needed to calculate the remaining Debian build dependencies." >&2
        printf '%s\n' dpkg-dev
        exit 3
    fi
    if ((show_only)); then
        echo "Install dpkg-dev to preview Debian Build-Depends: sudo apt install dpkg-dev" >&2
        exit 2
    fi
    apt-get install -y --no-remove --no-install-recommends -- dpkg-dev
fi
# The full source build may optionally include production GPL3 extensions.
mapfile -t modules < <(rrpk_selected_build_modules)
while IFS= read -r addon; do
    [[ -z $addon ]] || modules+=("$addon")
done < <(rrpk_optional_deb_build_modules)

# Internal packages are built by rrpk and are not fetched from APT.
# Patchbay's modules (audio, DSP, detectors, etc.) are separate local .debs,
# not distro prerequisites. Keep every patchbay-* subpackage out of APT and
# dpkg-checkbuilddeps's external-only expression, including future modules.
internal='^(librustyrig-patchbay-[a-z0-9+.-]+|librustyaxe-dev|librustyirc-dev|librustyscript-dev|librustyui-dev|librustyui-curses-dev|librustyui-gtk-dev|librrprotocol-dev|librustyrig-dev|rustyrig-dev|rustyrig-fwdsp)
declare -A requested=([build-essential]=1 [dpkg-dev]=1 [git]=1 [fakeroot]=1)
declare -A external_expr=()
for component in "${modules[@]}"; do
    control="src/$component/debian/control"
    [[ -r $control ]] || {
        echo "Missing $control. Run ./toolkit fetch with the same scope first." >&2
        exit 2
    }
    profiles=$(rrpk_module_build_profiles "$component")
    # The Dpkg module is part of dpkg-dev, not an external CPAN dependency.
    # Every profile/architecture restriction is resolved BEFORE choosing an
    # apt package. Retain version constraints for post-install verification.
    deps=$(perl -MDpkg::Control -MDpkg::Deps -MDpkg::Arch -e '
        my ($file, $profiles, $internal) = @ARGV;
        my $source = Dpkg::Control->new(type => Dpkg::Control::CTRL_INFO_SRC());
        $source->load($file) or die "Unable to parse $file\n";
        my @fields = grep { defined && length } map { $source->{$_} }
            qw(Build-Depends Build-Depends-Arch Build-Depends-Indep);
        my @profiles = grep { length } split /\s+/, $profiles;
        my $host = Dpkg::Arch::get_host_arch();
        my $deps = deps_parse(join(", ", @fields),
            build_dep => 1, use_profiles => 1, reduce_profiles => 1,
            build_profiles => \@profiles, use_arch => 1,
            reduce_arch => 1, host_arch => $host);
        defined $deps or die "Invalid Build-Depends in $file\n";
        my @external;
        for my $dep ($deps->get_deps()) {
            if ($dep->isa("Dpkg::Deps::Simple")) {
                next if $dep->{package} =~ /$internal/;
                push @external, $dep;
            } else {
                my @options = grep {
                    $_->isa("Dpkg::Deps::Simple") &&
                    $_->{package} !~ /$internal/
                } $dep->get_deps();
                push @external, $options[0] if @options;
            }
        }
        print join(", ", map { $_->output() } @external);
    ' "$control" "$profiles" "$internal") || exit 2
    external_expr[$component]=$deps
    # The field parser has already selected the appropriate side of any OR.
    # An APT provider resolves debhelper-compat via its real package name.
    mapfile -t names < <(printf '%s\n' "$deps" |
        perl -ne 'for my $dep (split /,\s*/) {
            $dep =~ /^([a-z0-9][a-z0-9+.-]*)/i or next;
            my $name = $1;
            $name = "debhelper" if $name eq "debhelper-compat";
            print "$name\n";
        }')
    for name in "${names[@]}"; do
        requested[$name]=1
    done
    if ((!list_missing)); then
        printf '  %-23s %s\n' "$component" "${profiles:-default}"
    fi
done
# APT never gets the entire legacy superset. It also should not install
# recommended packages unrelated to a compiler or selected SDK.
mapfile -t packages < <(printf '%s\n' "${!requested[@]}" | LC_ALL=C sort)
if (("${#packages[@]}" == 0)); then
    echo "No external build dependencies requested." >&2
    exit 2
fi
if ((list_missing)); then
    if ! command -v apt-get >/dev/null 2>&1; then
        echo "APT is required for the Debian dependency preview." >&2
        exit 2
    fi
    if ! simulation=$(LC_ALL=C apt-get --assume-no --no-remove --no-install-recommends --simulate install -- "${packages[@]}"); then
        echo "APT could not resolve the selected build dependencies. Review your package sources; no changes were made." >&2
        exit 2
    fi
    # Print exactly the packages APT would install or upgrade, including
    # transitive dependencies, with no terminal UI/logging noise.
    printf '%s\n' "$simulation" | awk '$1 == "Inst" {print $2}' | LC_ALL=C sort -u
    exit 0
fi
printf '\nSelected external build dependencies (%d):\n' "${#packages[@]}"
printf '  %s\n' "${packages[@]}"
if ((show_only)); then
    echo 'List-only mode: no APT or dpkg changes made.'
    exit 0
fi
audit=$(dpkg --audit)
if [[ -n $audit ]]; then
    printf 'Unfinished dpkg transactions:\n%s\n' "$audit" >&2
    echo "Repair dpkg before installing build dependencies." >&2
    exit 1
fi
if ! apt-get install -y --no-remove --no-install-recommends -- "${packages[@]}"; then
    echo 'Build dependency installation failed; no build was started.' >&2
    exit 1
fi
for name in "${packages[@]}"; do
    installed=$(dpkg-query -W -f='${Status}' "$name" 2>/dev/null || true)
    [[ $installed == 'install ok installed' ]] || {
        echo "Missing/unconfigured build package: $name" >&2
        exit 1
    }
done
if [[ -n $(dpkg --audit) ]]; then
    echo 'dpkg reports unfinished package operations.' >&2
    exit 1
fi
for component in "${modules[@]}"; do
    expr=${external_expr[$component]}
    [[ -z $expr ]] && continue
    if ! dpkg-checkbuilddeps -d "$expr" "src/$component/debian/control"; then
        echo "Unmet external Build-Depends for $component. Check source metadata." >&2
        exit 1
    fi
done
# wslay sometimes lacks a .pc file (Debian trixie); check actual linkage
# only when the selected modules require it, not as a universal prerequisite.
if [[ -n ${requested[libwslay-dev]+x} ]]; then
    probe=$(mktemp -d)
    trap 'rm -rf -- "$probe"' EXIT
    printf '%s\n' '#include <wslay/wslay.h>' \
        'int main(void) { wslay_event_context_free((wslay_event_context_ptr)0); return 0; }' |
        cc -x c - -o "$probe/wslay" -lwslay || {
            echo 'libwslay-dev header/link probe failed.' >&2
            exit 1
        }
fi
rrpk_banner success 'DEPENDENCY INSTALL COMPLETE' 'Only selected external build dependencies were installed.'

declare -A requested=([build-essential]=1 [dpkg-dev]=1 [git]=1 [fakeroot]=1)
declare -A external_expr=()
for component in "${modules[@]}"; do
    control="src/$component/debian/control"
    [[ -r $control ]] || {
        echo "Missing $control. Run ./toolkit fetch with the same scope first." >&2
        exit 2
    }
    profiles=$(rrpk_module_build_profiles "$component")
    # The Dpkg module is part of dpkg-dev, not an external CPAN dependency.
    # Every profile/architecture restriction is resolved BEFORE choosing an
    # apt package. Retain version constraints for post-install verification.
    deps=$(perl -MDpkg::Control -MDpkg::Deps -MDpkg::Arch -e '
        my ($file, $profiles, $internal) = @ARGV;
        my $source = Dpkg::Control->new(type => Dpkg::Control::CTRL_INFO_SRC());
        $source->load($file) or die "Unable to parse $file\n";
        my @fields = grep { defined && length } map { $source->{$_} }
            qw(Build-Depends Build-Depends-Arch Build-Depends-Indep);
        my @profiles = grep { length } split /\s+/, $profiles;
        my $host = Dpkg::Arch::get_host_arch();
        my $deps = deps_parse(join(", ", @fields),
            build_dep => 1, use_profiles => 1, reduce_profiles => 1,
            build_profiles => \@profiles, use_arch => 1,
            reduce_arch => 1, host_arch => $host);
        defined $deps or die "Invalid Build-Depends in $file\n";
        my @external;
        for my $dep ($deps->get_deps()) {
            if ($dep->isa("Dpkg::Deps::Simple")) {
                next if $dep->{package} =~ /$internal/;
                push @external, $dep;
            } else {
                my @options = grep {
                    $_->isa("Dpkg::Deps::Simple") &&
                    $_->{package} !~ /$internal/
                } $dep->get_deps();
                push @external, $options[0] if @options;
            }
        }
        print join(", ", map { $_->output() } @external);
    ' "$control" "$profiles" "$internal") || exit 2
    external_expr[$component]=$deps
    # The field parser has already selected the appropriate side of any OR.
    # An APT provider resolves debhelper-compat via its real package name.
    mapfile -t names < <(printf '%s\n' "$deps" |
        perl -ne 'for my $dep (split /,\s*/) {
            $dep =~ /^([a-z0-9][a-z0-9+.-]*)/i or next;
            my $name = $1;
            $name = "debhelper" if $name eq "debhelper-compat";
            print "$name\n";
        }')
    for name in "${names[@]}"; do
        requested[$name]=1
    done
    if ((!list_missing)); then
        printf '  %-23s %s\n' "$component" "${profiles:-default}"
    fi
done
# APT never gets the entire legacy superset. It also should not install
# recommended packages unrelated to a compiler or selected SDK.
mapfile -t packages < <(printf '%s\n' "${!requested[@]}" | LC_ALL=C sort)
if (("${#packages[@]}" == 0)); then
    echo "No external build dependencies requested." >&2
    exit 2
fi
if ((list_missing)); then
    if ! command -v apt-get >/dev/null 2>&1; then
        echo "APT is required for the Debian dependency preview." >&2
        exit 2
    fi
    if ! simulation=$(LC_ALL=C apt-get --assume-no --no-remove --no-install-recommends --simulate install -- "${packages[@]}"); then
        echo "APT could not resolve the selected build dependencies. Review your package sources; no changes were made." >&2
        exit 2
    fi
    # Print exactly the packages APT would install or upgrade, including
    # transitive dependencies, with no terminal UI/logging noise.
    printf '%s\n' "$simulation" | awk '$1 == "Inst" {print $2}' | LC_ALL=C sort -u
    exit 0
fi
printf '\nSelected external build dependencies (%d):\n' "${#packages[@]}"
printf '  %s\n' "${packages[@]}"
if ((show_only)); then
    echo 'List-only mode: no APT or dpkg changes made.'
    exit 0
fi
audit=$(dpkg --audit)
if [[ -n $audit ]]; then
    printf 'Unfinished dpkg transactions:\n%s\n' "$audit" >&2
    echo "Repair dpkg before installing build dependencies." >&2
    exit 1
fi
if ! apt-get install -y --no-remove --no-install-recommends -- "${packages[@]}"; then
    echo 'Build dependency installation failed; no build was started.' >&2
    exit 1
fi
for name in "${packages[@]}"; do
    installed=$(dpkg-query -W -f='${Status}' "$name" 2>/dev/null || true)
    [[ $installed == 'install ok installed' ]] || {
        echo "Missing/unconfigured build package: $name" >&2
        exit 1
    }
done
if [[ -n $(dpkg --audit) ]]; then
    echo 'dpkg reports unfinished package operations.' >&2
    exit 1
fi
for component in "${modules[@]}"; do
    expr=${external_expr[$component]}
    [[ -z $expr ]] && continue
    if ! dpkg-checkbuilddeps -d "$expr" "src/$component/debian/control"; then
        echo "Unmet external Build-Depends for $component. Check source metadata." >&2
        exit 1
    fi
done
# wslay sometimes lacks a .pc file (Debian trixie); check actual linkage
# only when the selected modules require it, not as a universal prerequisite.
if [[ -n ${requested[libwslay-dev]+x} ]]; then
    probe=$(mktemp -d)
    trap 'rm -rf -- "$probe"' EXIT
    printf '%s\n' '#include <wslay/wslay.h>' \
        'int main(void) { wslay_event_context_free((wslay_event_context_ptr)0); return 0; }' |
        cc -x c - -o "$probe/wslay" -lwslay || {
            echo 'libwslay-dev header/link probe failed.' >&2
            exit 1
        }
fi
rrpk_banner success 'DEPENDENCY INSTALL COMPLETE' 'Only selected external build dependencies were installed.'
