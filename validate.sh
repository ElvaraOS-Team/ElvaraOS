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
# Match the selected Live kernel, preset and every boot menu.
grep -qx linux-zen packages.x86_64
grep -qx linux-zen-headers packages.x86_64
for config in airootfs/etc/mkinitcpio.d/linux-zen.preset efiboot/loader/entries/0[12]-*.conf syslinux/archiso_{sys,pxe}-linux.cfg grub/{grub,loopback}.cfg; do
    grep -Fq '/vmlinuz-linux-zen' "$config" && grep -Fq '/initramfs-linux-zen.img' "$config" || {
        echo "Live kernel mismatch: $config" >&2
        exit 1
    }
done
echo "配置检查通过 v$version"
