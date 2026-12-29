# rrpk builds the split sources before rpmbuild, then packages staged binaries.
# No source tree is compiled inside rpmbuild, so an auto-generated
# debugsource package would have an empty file list and fail the build.
%global _debugsource_packages 0
# Fedora's debuginfo generator also adds a debugsource subpackage unless the
# complete debug_package macro is disabled for prebuilt, externally compiled
# payloads. Keeping it enabled produces an empty debugsourcefiles.list.
%global debug_package %{nil}

Name:           rustyrig-common
Version:        %{?rr_version}%{!?rr_version:1.2.0}
Release:        %{?rr_release}%{!?rr_release:1}%{?dist}
Summary:        RustyRig remote radio runtime and client/server
License:        GPL-2.0-only
URL:            https://github.com/PripyatAutomations/rrpk
Source0:        rustyrig-rpm-stage.tar.gz
BuildArch:      x86_64
AutoReqProv:    yes

%description
Remote radio client, server, transport and modular DSP runtime.

%package -n librustyaxe1
Summary:        RustyAxe shared runtime, scripting and IRC
%description -n librustyaxe1
Core C libraries for the RustyRig split source architecture.

%package -n librustyaxe-devel
Summary:        RustyAxe development headers and pkgconfig metadata
Requires:       librustyaxe1%{?_isa} = %{version}-%{release}
%description -n librustyaxe-devel
Headers, linker names and pkgconfig files for RustyAxe, RustyScript and RustyIRC.

%package -n librrprotocol1
Summary:        RustyRig network protocol runtime
%description -n librrprotocol1
Shared protocol transport library.

%package -n librrprotocol-devel
Summary:        RustyRig network protocol SDK
Requires:       librrprotocol1%{?_isa} = %{version}-%{release}
%description -n librrprotocol-devel
Protocol headers, pkgconfig and linker names.

%package -n librustyrig1
Summary:        RustyRig shared radio graph runtime
Requires:       librustyaxe1%{?_isa} = %{version}-%{release}
Requires:       librrprotocol1%{?_isa} = %{version}-%{release}
%description -n librustyrig1
Shared graph and radio runtime library.

%package -n librustyrig-devel
Summary:        RustyRig graph development SDK
Requires:       librustyrig1%{?_isa} = %{version}-%{release}
%description -n librustyrig-devel
Headers and linker metadata for RustyRig graph integration.

%package -n rustyrig-fwdsp
Summary:        RustyRig out-of-process GStreamer DSP engine
Requires:       librustyrig1%{?_isa} = %{version}-%{release}
%description -n rustyrig-fwdsp
FWDSP worker and manager used by audio routing.

%if 0%{?with_lv2dsp}
%package -n rustyrig-lv2dsp
Summary:        Optional native Lilv LV2 DSP process
Requires:       librustyrig1%{?_isa} = %{version}-%{release}
%description -n rustyrig-lv2dsp
Independent native LV2 plugin host, supervised by the shared worker manager.
%endif

%package -n rustyrig-client
Summary:        RustyRig TUI radio client
Requires:       rustyrig-fwdsp%{?_isa} = %{version}-%{release}
Requires:       librrprotocol1%{?_isa} = %{version}-%{release}
%description -n rustyrig-client
Client executable and its receive-routing modules.

%package -n rustyrig-client-gtk
Summary:        RustyRig GTK3 radio client
Requires:       rustyrig-client%{?_isa} = %{version}-%{release}
%description -n rustyrig-client-gtk
GTK3 client module and user-interface assets.

%package -n rustyrig-server
Summary:        RustyRig remote radio server
Requires:       rustyrig-fwdsp%{?_isa} = %{version}-%{release}
%description -n rustyrig-server
Server executable and optional separately packaged backends.

%if 0%{?with_hamlib}
%package -n rustyrig-server-hamlib
Summary:        Optional Hamlib radio backend for RustyRig server
Requires:       rustyrig-server%{?_isa} = %{version}-%{release}
%description -n rustyrig-server-hamlib
Hamlib integration, built only when explicitly enabled.
%endif

%prep
%setup -q -c -T
tar -xzf %{SOURCE0}

%build
# Source compilation is carried out by rrpk from pinned split checkouts,
# with the exact component revisions recorded in the staged source manifest.

%install
mkdir -p %{buildroot}
cp -a stage/. %{buildroot}/
# Avoid accidental pre-existing file ownership from the build environment.
find %{buildroot} -type f -name '*.la' -delete

%files -n librustyaxe1
%{_libdir}/librustyaxe.so.*
%{_prefix}/lib/rustyrig/modules/audio/
%{_prefix}/lib/rustyrig/modules/http/
%{_libdir}/librustyscript.so.*
%{_libdir}/librustyirc.so.*
%{_libdir}/librustyui.so.*
%{_libdir}/librustyui-curses.so.*

%files -n librustyaxe-devel
%{_includedir}/librustyaxe/
%{_includedir}/librustyscript/
%{_includedir}/librustyirc/
%{_includedir}/librustyui/
%{_libdir}/librustyaxe.so
%{_libdir}/librustyscript.so
%{_libdir}/librustyirc.so
%{_libdir}/librustyui.so
%{_libdir}/librustyui-curses.so
%{_libdir}/pkgconfig/librustyaxe.pc
%{_libdir}/pkgconfig/librustyscript.pc
%{_libdir}/pkgconfig/librustyirc.pc
%{_libdir}/pkgconfig/librustyui.pc
%{_libdir}/pkgconfig/librustyui-curses.pc
%{_libdir}/pkgconfig/librustyui-gtk.pc

%files -n librrprotocol1
%{_libdir}/librrprotocol.so.*

%files -n librrprotocol-devel
%{_includedir}/librrprotocol/
%{_libdir}/librrprotocol.so
%{_libdir}/pkgconfig/librrprotocol.pc

%files -n librustyrig1
%{_libdir}/librustyrig.so.*

%files -n librustyrig-devel
%{_includedir}/librustyrig/
%{_includedir}/rrgpio/
%{_includedir}/rrbridge/
%{_includedir}/rustyrig/
%{_libdir}/librustyrig.so
%{_libdir}/pkgconfig/librustyrig.pc
%{_includedir}/libfwdspmgr/
%{_includedir}/fwdsp/
%{_libdir}/libfwdspmgr.so

%files -n rustyrig-fwdsp
%{_libdir}/libfwdspmgr.so.*
%{_prefix}/libexec/rustyrig/fwdsp

%if 0%{?with_lv2dsp}
%files -n rustyrig-lv2dsp
%{_prefix}/libexec/rustyrig/rrlv2dsp
%endif

%files -n rustyrig-client
%{_bindir}/rrclient
%{_bindir}/gmatrix
%{_prefix}/libexec/rustyrig/rr-time-set-helper
%{_prefix}/lib/rustyrig/modules/rrclient/rrclient-recording-codecs.so
%dir %{_prefix}/lib/rustyrig/modules/rrclient
%{_datadir}/rustyrig/scripts/client/
%{_datadir}/rustyrig/channels/
%{_sharedstatedir}/rustyrig/sql/sqlite.client.sql

%files -n rustyrig-client-gtk
%{_libdir}/librustyui-gtk.so.*
%{_libdir}/librustyui-gtk.so
%{_prefix}/lib/rustyrig/modules/rrclient/rrclient-gtk.so
%{_datadir}/applications/rustyrig-client.desktop
%{_datadir}/applications/rustyrig-rrr.desktop
%{_datadir}/icons/hicolor/48x48/apps/rustyrig.png

%files -n rustyrig-server
%{_bindir}/rrserver
%{_bindir}/rr-dds-si5351
%{_bindir}/rr-get-audit-log
%{_bindir}/rr-get-chat-log
%{_bindir}/rr-get-ptt-log
%{_bindir}/rr-audio-preflight
%{_prefix}/lib/rustyrig/modules/rrserver/
%{_prefix}/lib/rustyrig/rrhashpass
%{_prefix}/libexec/rustyrig/rrserver-support-bundle
%{_sharedstatedir}/rustyrig/sql/sqlite.master.sql
%{_sharedstatedir}/rustyrig/sql/sqlite.master.preload.sql

%if 0%{?with_hamlib}
%files -n rustyrig-server-hamlib
%{_prefix}/libexec/rustyrig/rrhamlib
%endif

%files
%{_prefix}/lib/rustyrig/admin-permissions
%{_prefix}/lib/rustyrig/mapdata-fetch
%{_prefix}/lib/rustyrig/mapdata-import
%{_prefix}/share/pkgconfig/rustyrig-worker.pc
%{_datadir}/doc/rustyrig/SOURCE-REFS
