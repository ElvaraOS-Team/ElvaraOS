#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
mode=${1:---release}
source ./dependencies.lock

# Optional replacement for https://github.com/ only during Git downloads.
git_download() {
    local base=${ELVARA_GITHUB_BASE:-} attempt
    local -a opts=()
    if [[ -n $base ]]; then
        [[ $base == https://* && $base != *@* && $base != *[[:space:]]* ]] || {
            echo 'Use an HTTPS GitHub mirror base without credentials' >&2
            return 2
        }
        opts+=(-c "url.${base%/}/.insteadOf=https://github.com/")
    fi
    for attempt in 1 2 3; do
        if git "${opts[@]}" "$@"; then return 0; fi
        if (( attempt < 3 )); then sleep "$((attempt * 3))"; fi
    done
    return 1
}

fetch_component() {
    local url=$1 rev=$2 dest=$3
    [[ $rev =~ ^[0-9a-f]{40}$ ]] || return 1
    git init -q "$dest"
    git -C "$dest" remote add origin "$url"
    git_download -C "$dest" fetch --depth=1 origin "$rev"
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
# Only rewrite the disposable profile. Keep CI and development defaults unchanged.
configure_arch_mirrors() {
    local policy=${ELVARA_ARCH_MIRRORS:-} server repo
    if [[ -z $policy ]]; then
        policy=system
        if [[ $mode == --release ]]; then policy=cn; fi
    fi
    case "$policy" in
        system) return 0 ;;
        cn|slow) ;;
        *) echo 'ELVARA_ARCH_MIRRORS must be cn, slow or system' >&2; return 2 ;;
    esac
    local -a servers=(
        https://mirrors.ustc.edu.cn/archlinux
        https://mirrors.tuna.tsinghua.edu.cn/archlinux
        https://mirrors.bfsu.edu.cn/archlinux
        https://mirrors.aliyun.com/archlinux
        https://mirrors.zju.edu.cn/archlinux
    )
    local list="$stage/mirrors" config="$profile/pacman.conf"
    local -a probe_opts=(--connect-timeout 6 --max-time 15)
    if [[ $policy == slow ]]; then
        probe_opts=(--connect-timeout 15 --max-time 30 --retry 1 --retry-delay 2)
    fi
    : > "$list"
    for server in "${servers[@]}"; do
        echo "Checking Arch mirror: $server"
        for repo in core extra; do
            curl -fsSL "${probe_opts[@]}" --range 0-31 \
                -o "$stage/probe" "$server/$repo/os/x86_64/$repo.db" &&
                [[ $(od -An -tx1 -N2 "$stage/probe" | tr -d ' ') == 1f8b ]] || continue 2
        done
        printf 'Server = %s/$repo/os/$arch\n' "$server" >> "$list"
    done
    if [[ ! -s $list ]]; then
        echo "No reachable Arch mirrors. Try ELVARA_ARCH_MIRRORS=system bash build.sh --release" >&2
        return 1
    fi
    cat "$list"
    awk -v slow="$policy" '
        NR==FNR { mirrors = mirrors $0 ORS; next }
        /^Include *= *\/etc\/pacman.d\/mirrorlist/ { printf "%s", mirrors; count++; next }
        /^ParallelDownloads *=/ {
            if (slow == "slow") {
                print "ParallelDownloads = 1"
                print "XferCommand = /usr/bin/curl -fL --connect-timeout 20 --speed-limit 1 --speed-time 90 --retry 2 --retry-delay 3 -o %o %u"
            } else print "ParallelDownloads = 2"
            next
        }
        {print}
        END {if (count != 2) exit 1}
    ' "$list" "$config" > "$stage/pacman.cn"
    mv "$stage/pacman.cn" "$config"
}
configure_arch_mirrors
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
            git_download -C ElvaraInstaller submodule update --init --recursive --depth 1
        fi
        cd ElvaraInstaller
        if [[ -f test_shorin.py ]]; then
            python3 -B -m unittest -v test_shorin
        fi
        # The installer owns .venv. Scope pip settings to this build subshell.
        if [[ -n ${ELVARA_PIP_INDEX_URL:-} ]]; then
            export PIP_INDEX_URL="$ELVARA_PIP_INDEX_URL"
            echo "pip: using custom index"
        elif [[ $mode != --ci ]]; then
            export PIP_INDEX_URL=https://pypi.tuna.tsinghua.edu.cn/simple/
            echo "pip: using Tsinghua TUNA mirror"
        fi
        export PIP_DISABLE_PIP_VERSION_CHECK=1
        export PIP_DEFAULT_TIMEOUT="${PIP_DEFAULT_TIMEOUT:-30}"
        export PIP_RETRIES="${PIP_RETRIES:-2}"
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
