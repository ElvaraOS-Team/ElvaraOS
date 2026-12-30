#!/usr/bin/env bash
set -euo pipefail
export ELVARA_ARCH_MIRRORS=system
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp dependencies.lock build*.sh "$tmp/"
cd "$tmp"
mkdir -p efiboot grub syslinux output bin airootfs/usr/local/{share/ElvaraInstaller/custom,bin}
touch profiledef.sh packages.x86_64 pacman.conf bootstrap_packages
touch airootfs/usr/local/share/ElvaraInstaller/ElvaraInstaller
echo '#!/bin/bash' > airootfs/usr/local/bin/ElvaraOSTools
echo old > output/test.iso
cat > bin/mkarchiso <<'EOF'
#!/usr/bin/env bash
set -eu
[[ -x $6/airootfs/usr/local/bin/ElvaraOSTools ]] || exit 3
echo new > "$5/test.iso"
exit "$RESULT"
EOF
printf '#!/usr/bin/env bash\nexec "$@"\n' > bin/sudo
printf '#!/usr/bin/env bash\nexit 0\n' > bin/chown
chmod +x bin/*
export PATH="$PWD/bin:$PATH"
status=0
RESULT=7 bash build-personal.sh || status=$?
[[ $status == 7 && $(cat output/test.iso) == old ]]
RESULT=0 bash build-personal.sh
[[ $(cat output/test.iso) == new && -f airootfs/usr/local/bin/ElvaraOSTools ]]
! compgen -G '.elvara.*' > /dev/null || exit 1
echo "模拟构建通过"
