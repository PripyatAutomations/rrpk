#!/usr/bin/env bash
set -euo pipefail
scope=all
for a in "$@"; do
  case "$a" in --with-client) scope=client;; --with-server) scope=server;; --all) scope=all;; *) echo "Unknown option: $a" >&2; exit 2;; esac
done
names=()
case "$scope" in
  client) names=(rustyrig-client-gtk rustyrig-client);;
  server) names=(rustyrig-server-hamlib rustyrig-server);;
  all) names=(rustyrig-client-gtk rustyrig-client rustyrig-server-hamlib rustyrig-server rustyrig-fwdsp librustyrig-devel librustyrig1 librrprotocol-devel librrprotocol1 librustyaxe-devel librustyaxe1);;
esac
installed=()
for n in "${names[@]}"; do rpm -q "$n" >/dev/null 2>&1 && installed+=("$n") || :; done
(("${#installed[@]}")) || { echo 'No matching RustyRig RPM packages installed.'; exit 0; }
if ((EUID == 0)); then dnf remove -y -- "${installed[@]}"
else sudo dnf remove -y -- "${installed[@]}"; fi
