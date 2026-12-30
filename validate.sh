#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
for script in build*.sh profiledef.sh validate.sh test-build.sh; do
    bash -n "$script"
done
version=$(sed -n 's/^iso_version="\([0-9.]*\)"$/\1/p' profiledef.sh)
[[ -n $version && $(head -1 publish_info.md) == "# v$version" ]] || {
    echo "版本不匹配，请检查 profiledef.sh 和 publish_info.md" >&2
    exit 1
}
for file in syslinux/syslinux.cfg efiboot/loader/loader.conf efiboot/loader/entries/01-archiso-linux.conf packages.x86_64; do
    [[ -s $file ]] || { echo "缺失或为空: $file" >&2; exit 1; }
done
awk 'NF && $1 !~ /^#/ && seen[$1]++ {print "重复软件包:", $1; failed=1} END {exit failed}' packages.x86_64
echo "配置检查通过 v$version"
