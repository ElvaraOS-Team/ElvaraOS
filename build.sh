#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
mode=${1:---release}
source ./dependencies.lock

fetch_component() {
    local url=$1 rev=$2 dest=$3
    [[ $rev =~ ^[0-9a-f]{40}$ ]] || return 1
    git init -q "$dest"
    git -C "$dest" remote add origin "$url"
    git -C "$dest" fetch --depth=1 origin "$rev"
    git -C "$dest" checkout -q --detach "$rev"
}
case "$mode" in
    --release) output="$root/out" ;;
    --dev) output="$root/output" ;;
    --ci) output="$root/output" ;;
    *) echo "Usage: bash build.sh [--release|--dev|--ci]" >&2; exit 2 ;;
esac

if [[ $mode == --ci ]]; then
    bash validate.sh
    pacman -Syu --needed --noconfirm archiso git python dotnet-sdk
fi

priv=()
if (( EUID != 0 )); then priv=(sudo); fi
stage=$(mktemp -d "$root/.elvara.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
profile="$stage/profile"
mkdir "$profile"
cp -a airootfs efiboot grub syslinux profiledef.sh packages.x86_64 pacman.conf bootstrap_packages "$profile/"
installer="$profile/airootfs/usr/local/share/ElvaraInstaller"
tool="$profile/airootfs/usr/local/bin/ElvaraOSTools"

if [[ $mode != --dev || -n ${INSTALLER_SRC:-} || ! -f $installer/ElvaraInstaller || ! -d $installer/custom ]]; then
    rm -rf -- "$installer"
    mkdir -p "$installer"
    (
        cd "$stage"
        if [[ $mode == --dev && -n ${INSTALLER_SRC:-} ]]; then
            # Use a disposable copy, including the locally checked-out submodules.
            src=$INSTALLER_SRC
            [[ $src == /* ]] || src="$root/$src"
            mkdir ElvaraInstaller
            tar -C "$src" --exclude=.git --exclude=.venv --exclude=venv --exclude=dist --exclude=build -cf - . |
                tar -C ElvaraInstaller -xf -
        else
            fetch_component https://github.com/ElvaraOS-Team/ElvaraInstaller.git "$INSTALLER_REV" ElvaraInstaller
            git -C ElvaraInstaller submodule update --init --recursive --depth 1
        fi
        cd ElvaraInstaller
        python3 -m venv venv
        source venv/bin/activate
        python3 -m pip install --upgrade pip
        python3 -m pip install -r requirements.txt
        chmod +x package.sh
        ./package.sh
        cp -a dist/ElvaraInstaller custom "$installer/"
        find "$installer/custom" -name .git -type f -delete
    )
fi

if [[ $mode != --dev || ! -f $tool ]]; then
    (
        cd "$stage"
        fetch_component https://github.com/ElvaraOS-Team/ElvaraOS-Toolbox.git "$TOOLBOX_REV" ElvaraOS-Toolbox
        cd ElvaraOS-Toolbox
        dotnet publish ElvaraOSTools/ElvaraOSTools.csproj -c Release -r linux-x64 \
            --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true \
            -p:PublishReadyToRun=true -p:PublishTrimmed=true -o publish
        install -D -m755 publish/ElvaraOSTools "$tool"
    )
fi
chmod +x "$installer/ElvaraInstaller" "$tool"

# 失败时保留工作目录供检查，避免递归删除仍挂载的文件系统。
mkdir "$stage/out"
work=$(mktemp -d "$root/.archiso.XXXXXXXX")
echo "archiso 工作目录: $work"
"${priv[@]}" mkarchiso -v -w "$work" -o "$stage/out" "$profile"
"${priv[@]}" rm -rf -- "$work"
shopt -s nullglob
images=("$stage/out/"*.iso)
[[ ${#images[@]} == 1 && -s ${images[0]} ]] || exit 1
"${priv[@]}" chown "$(id -u):$(id -g)" "${images[0]}"
mkdir -p "$output"
mv -f -- "${images[0]}" "$output/"
echo "构建成功: $output/${images[0]##*/}"
