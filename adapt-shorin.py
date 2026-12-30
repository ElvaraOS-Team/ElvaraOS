"""Adapt the pinned upstream checkout inside the disposable ISO build tree."""
import ast
import re
import sys
from pathlib import Path


def replace(text, old, new):
    if text.count(old) != 1:
        raise ValueError(f"Shorin interface changed: {old!r}")
    return text.replace(old, new)


def adapt(custom):
    setup = custom / "shorin-arch-setup"
    entry = setup / "install.sh"
    plugin = custom / "custom.py"
    py = plugin.read_text(encoding="utf8")
    sh = entry.read_text(encoding="utf8")

    py = replace(py, "'shorindms'", "'shorindmsgit'")
    py = re.sub(r"^ +\('hyprniri',.*\n", "", py, flags=re.M)
    # User accounts are already provisioned. Pass only the desktop identifier.
    start = py.index("        config = {")
    end = py.index("        customize_sh =", start)
    py = py[:start] + py[end:]
    start = py.index("        system.arch_chroot(mount_point, ['bash', '/root/customize")
    end = py.index("    def _pick_desktop(", start)
    py = py[:start] + '''        try:
            system.arch_chroot(mount_point, ['bash', '/root/customize_system.sh'])
            system.arch_chroot(mount_point, [
                'bash', '/root/shorin-arch-setup/install.sh', desktop_env
            ])
        finally:
            shutil.rmtree(shorin_dst, ignore_errors=True)
            for path in [customize_dst, os.path.join(mount_point, 'tmp', 'shorin_install_user')]:
                try:
                    os.remove(path)
                except FileNotFoundError:
                    pass

''' + py[end:]
    sh = replace(sh, "\nselect_desktop\nselect_optional_modules\n", '''
export DESKTOP_ENV="$1"
OPTIONAL_MODULES=(03b-gpu-driver.sh 07-grub-theme.sh 99-apps.sh)
exec </dev/null
''')
    sh = replace(sh, 'warn "Unknown selection, skipping desktop setup."', 'echo "Unsupported desktop: $DESKTOP_ENV" >&2; exit 2')
    sh = replace(sh, 'error "Module not found: $module"\n        continue',
                 'error "Module not found: $module"\n        exit 1')
    sh = sh[:sh.index('echo -e "${H_YELLOW}>>> System requires a REBOOT.')] + 'exit 0\n'
    # Match upstream SESSION names, including Ly's instance units.
    sh = replace(sh, "# --- Completion ---", r'''
if [[ "$DESKTOP_ENV" != none ]]; then
    if [[ ! -s /usr/share/wayland-sessions/$SESSION.desktop &&
          ! -s /usr/share/xsessions/$SESSION.desktop ]]; then
        echo "ElvaraOS: missing desktop session: $SESSION" >&2
        exit 1
    fi
    dm=false
    for unit in /etc/systemd/system/display-manager.service /etc/systemd/system/*.wants/ly*@*.service; do
        if [[ -e "$unit" ]]; then dm=true; break; fi
    done
    if [[ "$dm" != true ]]; then
        echo "ElvaraOS: no enabled display manager for $SESSION" >&2
        exit 1
    fi
    systemctl set-default graphical.target || exit 1
fi

# ElvaraInstaller dev_custom installs linux-zen on a conventional /boot.
if ! mkinitcpio -P; then
    echo "ElvaraOS: initramfs generation failed. Check /boot space and mkinitcpio output." >&2
    exit 1
fi
for image in /boot/vmlinuz-linux-zen /boot/initramfs-linux-zen.img; do
    if [[ ! -s "$image" ]]; then
        echo "ElvaraOS: missing or empty $image" >&2
        exit 1
    fi
done

# --- Completion ---''')
    utils = setup / "scripts/00-utils.sh"
    util = replace(utils.read_text(encoding="utf8"), 'choice </dev/tty; then', 'choice </dev/null; then')

    # 01a-base installs yay and paru after configuring the package repository.
    customize = custom / "customize_system.sh"
    shell = customize.read_text(encoding="utf8")
    shell = shell[:shell.index("mkdir -p /build/go-cache")] + "cd /tmp || exit 1\n" + shell[shell.index("systemctl enable earlyoom"):]
    customize.write_text(shell, encoding="utf8", newline="\n")

    options = next(ast.literal_eval(node.value) for node in ast.walk(ast.parse(py))
                   if isinstance(node, ast.Assign) and ast.unparse(node.targets[0]) == "DESKTOP_OPTIONS")
    for key, *_ in options:
        if not re.search(rf"^ +{re.escape(key)}\)", sh, re.M):
            raise ValueError(f"Unsupported desktop: {key}")
    for name in re.findall(r'[\w-]+\.sh\b', sh[sh.index('export DESKTOP_ENV="$1"'):sh.index('mapfile -t MODULES')]):
        if not (setup / "scripts" / name).is_file():
            raise FileNotFoundError(name)
    for path, content in [(entry, sh), (plugin, py), (utils, util)]:
        path.write_text(content, encoding="utf8", newline="\n")
    print(f"Validated {len(options)} desktop choices")


if __name__ == "__main__":
    adapt(Path(sys.argv[1]))
