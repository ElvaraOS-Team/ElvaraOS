# ElvaraOS

[![Release](https://img.shields.io/github/v/release/EveGlowLuna/ElvaraOS?style=flat-square)](https://github.com/EveGlowLuna/ElvaraOS/releases)
[![Build Status](https://img.shields.io/github/actions/workflow/status/EveGlowLuna/ElvaraOS/build.yml?style=flat-square)](https://github.com/EveGlowLuna/ElvaraOS/actions/workflows/build.yml)
[![License](https://img.shields.io/badge/license-GPLv3-blue?style=flat-square)](https://github.com/EveGlowLuna/ElvaraOS/blob/main/LICENSE)

官网：https://elvaraos.eveglowsite.top

ElvaraOS 是一个基于 Arch Linux 的 LiveCD 发行版，提供图形化安装器和开箱即用的中文桌面体验。

## 项目结构

```
ElvaraOS/
├── airootfs/          # Live 系统根文件系统覆盖层
│   ├── etc/           # 系统配置（hostname, systemd, fcitx5, 网络等）
│   └── root/          # root 用户文件
├── efiboot/           # systemd-boot UEFI 启动配置
├── grub/              # GRUB 备用配置（当前未启用）
├── syslinux/          # Syslinux BIOS 启动配置
├── .github/workflows/ # GitHub Actions CI/CD 流水线
├── build.sh           # 完整构建脚本（克隆依赖 + mkarchiso）
├── build-personal.sh  # 本地构建脚本（用于开发时测试新功能）
├── build-workflow.sh  # CI 构建脚本
├── profiledef.sh      # archiso 配置文件
├── packages.x86_64    # 软件包清单
├── pacman.conf        # 构建用 pacman 配置
└── publish_info.md    # 发布说明
```

## 构建与检查

在 Arch Linux 上安装依赖，确保构建分区有足够的可用空间。

```bash
sudo pacman -Syu --needed archiso git python dotnet-sdk sudo
bash validate.sh
bash test-build.sh
bash build.sh --release
```

| 用途 | 命令 | 输出目录 |
|---|---|---|
| 本地正式构建 | `bash build.sh` 或 `bash build.sh --release` | `out/` |
| 开发测试 | `bash build-personal.sh` 或 `bash build.sh --dev` | `output/` |
| CI 专用 | `bash build-workflow.sh` | `output/` |

CI 入口在特权 Arch 容器内以 root 运行，会更新系统并安装依赖。发布请使用 GitHub Actions 的 Build ISO 手动工作流，并从干净的检出目录构建。发布流程要求 output/ 只有一个 ISO。R2 按 SHA256 分目录保存镜像，回读校验通过后才发布。历史镜像不会自动删除，需留意存储用量。

开发模式优先复用 airootfs 内已有的安装器和工具箱。需要重新编译组件时，在 dependencies.lock 更新对应的完整 Git 提交号，并在没有预置组件的检出目录中测试。INSTALLER_REV 对应 dev_custom，SETUP_REV 指向 [Shorin 上游](https://github.com/SHORiN-KiWATA/shorin-arch-setup)，TOOLBOX_REV 对应工具箱默认分支。开发与正式构建使用同一份 Shorin。构建时 adapt-shorin.py 适配临时副本，将交互菜单替换为安装器选择并禁用自动重启。预置安装器不会重新适配。锁文件不包含 Arch 软件包、容器和语言包依赖。

构建使用独立的临时副本。成功后仅替换同名 ISO。mkarchiso 失败时保留日志中标出的 .archiso.* 工作目录，清理前请确认其中没有挂载点。

推送和 PR 会运行配置检查和模拟构建。模拟测试使用替代命令验证输出保护和清理逻辑。正式发布前还需在 BIOS 和 UEFI 下分别启动真实 ISO，检查桌面和安装器。

## 引导方式

| 模式 | 引导程序 |
|------|----------|
| BIOS | Syslinux |
| UEFI | systemd-boot |

## 默认桌面环境

- **Cinnamon**（自 v2.0 起，此前为 GNOME）
- 安装器内置多种桌面选项（KDE、GNOME、Niri、Labwc、Hyprland 等）

## 相关项目

- **[ElvaraInstaller](https://github.com/EveGlowLuna/ElvaraInstaller)** — 图形化 Arch Linux 安装器，提供 Qt GUI 和 CLI 双界面，支持 UEFI/BIOS、分区、引导配置、桌面环境选择等
- **[ElvaraOS-Toolbox](https://github.com/EveGlowLuna/ElvaraOS-Toolbox)** — 系统管理工具箱（基于 Avalonia UI / .NET），包括包管理增强、NVIDIA 工具、系统维护、systemd 服务管理等
- **[ElvaraOS-Website](https://github.com/EveGlowLuna/ElvaraOS-Website)** — 项目官网源码（Vue 3 + Vite）

## 下载

最新 ISO 可从 [GitHub Releases](https://github.com/EveGlowLuna/ElvaraOS/releases) 获取，或访问 [官网](https://elvaraos.eveglowsite.top) 了解更多信息。

## 许可证

GNU General Public License v3.0


## 彩蛋

此项目的 Stone Badge：

![Stone Badge](https://stone.professorlee.work/api/stone/EveGlowLuna/ElvaraOS)