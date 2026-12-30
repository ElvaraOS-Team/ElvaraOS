# v2.4.0

## 主要更新内容

### 安装器

- 参照 [shorin-arch-setup](https://github.com/SHORiN-KiWATA/shorin-arch-setup)，用 Python 重构安装流程。图形界面和命令行现在共用同一套安装步骤。
- 手动分区时，在格式化根分区前检查 EFI 系统分区的类型、文件系统和占用状态，防止误将 EFI 分区格式化为根分区。
- 安装桌面后检查会话文件、登录管理器和默认启动目标。安装结束前重新生成并检查内核启动镜像和 GRUB 配置。
- 可选应用批量安装失败时逐项重试，并在安装报告中列出仍未安装成功的软件。

### LiveCD

- 统一 Linux Zen 内核的启动镜像配置和引导菜单中的文件路径，修正部分启动项仍指向标准 Linux 内核的问题。
- 在进入桌面前检查中文字体。若系统无法识别已安装的中文字体，自动重建字体缓存，减少首次登录时中文显示为方框的情况。
- 默认优先使用中科大、北外、阿里云、浙大和清华的 HTTPS 镜像，保留原有镜像作为后备。安装器选择国内镜像时不再依赖 IP 定位和在线测速。

## 历史更新

### v2.0

- 切换桌面环境为Cinnamon。
- 可在安装器自行选择需要的桌面环境。感谢 [SHORiN-KiWATA/shorin-arch-setup](https://github.com/SHORiN-KiWATA/shorin-arch-setup) 仓库。

### v2.1

- 修复ElvaraOS无法打开的bug。

### v2.2

- 修复ElvaraInstaller对系统图标复制失败的问题（commit cab11fdfe953edc187af1ab4647eecda549b5449）
- 修复ElvaraInstaller的EFI索引错位、重复定义问题（commit 7c94ecca59761477b50038a821d9d657fb3bc70a）

### v2.3

- 尝试修复ElvaraInstaller使用shorin-arch-setup时仍出现无终端的错误。

#### v2.3.x

- 同步最新版本软件仓库
- 修复脚本问题（#2 #3 #4 #5）感谢[@althaneda](https://github.com/althaneda)

> [!WARNING]
> 最新版与旧版安装器均会安装最新版本的软件。现有镜像仓库只维护最新两个的版本。
> 由于项目所有权变更，v2.3以前的任何版本均无法正常继续进行安装，请下载v2.3以后的版本。

