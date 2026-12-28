# ArchLinux 配置文档

## 创建新用户

### 创建用户

```bash
useradd -m yunus    # 新增用户
passwd yunus        # 设置用户密码
```

###  授予 sudo 权限

使用 `EDITOR=nano visudo` 命令，在文件末尾增加如下行：

```sudoers
yunus ALL=(ALL:ALL) ALL
```

### 切换用户

使用 `su - yunus` 切换用户，或 `logout` 登出后使用新用户登录。

---

## 更新系统

```bash
sudo pacman -Syuu
```

---

## 安装基础工具

### 网络

| 软件包 | 说明 |
|--------|------|
| `networkmanager` | 网络连接管理器 |
| `iwd` | 无线网络连接 (WiFi) |
| `dhcpcd` | 自动获取 IP 地址 |
| `net-tools` | 网络工具集 |
| `openbsd-netcat` | `nc` 网络工具 |
| `socat` | 双向转发 TCP、UDP、Unix 套接字和串口数据 |
| `autossh` | 自动 SSH 端口转发、内网穿透 |
| `lftp` | FTP 客户端（Dolphin 内置 FTP 但无 Dolphin 时仍需通用客户端） |

### 编辑器

| 软件包 | 说明 |
|--------|------|
| `vim` | 通用终端编辑器（可从源码编译） |
| `ex-vi-compat` | 由 Vim 提供兼容模式的 vi 和 ex 命令，与独立的 vi 包冲突 |
| `gvim` | Vim 的 GUI 版本（可选） |
| `emacs` | 强大编辑器，依赖其 Org-Mode（可选） |
| `helix` | Rust 编写的轻量终端编辑器 |
| `winc-right-sidebar` | 可选，运行 `cctl restore winc` 从 GitHub Releases 安装或升级右侧栏版，随后运行 `cctl apply winc` |
| `nano` | 轻量非模式终端编辑器 |
| `ed` | 原始的行编辑器 |
| `typora-free` | Markdown 编辑器（AUR） |

### Shell & 终端工具

| 软件包 | 说明 |
|--------|------|
| `zsh` | 功能更丰富的 Shell |
| `tmux` | 终端复用工具 |
| `dtach` / `dvtm` | 更轻量的终端复用/平铺窗口工具 |
| `foot` | 默认 Wayland 终端 |
| `rofi` | 程序启动器（已支持 Wayland） |

### 文件管理

| 软件包 | 说明 |
|--------|------|
| `yazi` | 终端文件管理器 |
| `vifm` | Vim 风格文件管理器 |
| `nnn` | 极简文件管理器 |
| `file-roller` | 图形化压缩包管理器 |
| `7zip` | 7z 压缩与解压 |
| `zip` | 创建 ZIP 压缩包 |
| `zenity` | GTK 对话框 |

### 搜索与文本处理

| 软件包 | 说明 |
|--------|------|
| `ripgrep` (`rg`) | 代码库文本搜索（Rust 实现，优于 grep） |
| `the_silver_searcher` (`ag`) | 文本搜索工具（优于 grep） |
| `fd` | 文件搜索（比 find 更友好） |
| `fzf` | 模糊搜索工具 |
| `bat` | `cat` 的上位替代（语法高亮等） |
| `jq` | JSON 格式化工具 |
| `ctags` | 生成 tags 文件 |
| `astyle` | 代码格式化 |
| `less` | 分页查看文本文档 |

### 开发工具

| 软件包 | 说明 |
|--------|------|
| `git` | 版本管理 |
| `wget` | 命令行下载工具 |
| `curl` / `xh` | HTTP 客户端（`xh` 兼容 httpie 语法，Rust 实现） |
| `python` | 通用脚本语言 |
| `uv` | 管理 Python 版本、项目和虚拟环境 |
| `nodejs` | Node 环境，用于运行语言服务器 |
| `npm` | Node.js 包管理器 |
| `sbcl` | Steel Bank Common Lisp 解释器 |
| `rlwrap` | REPL 包装器 |
| `binsider` | 二进制分析工具 |

### 系统工具

| 软件包 | 说明 |
|--------|------|
| `polkit` | 现代化特权授权工具 |
| `usbutils` | 通过 lsusb 查看 USB 设备 |
| `fastfetch` | 展示系统信息 |
| `bc` | 基础计算器 |
| `bottom` | 任务管理器（top 的替代，更友好直观） |
| `sc-im` | 终端表格处理工具（Vim 风格交互） |
| `mdp` | 终端文稿演示工具（类似 PPT） |

### 加密工具

| 软件包 | 说明 |
|--------|------|
| `age` | 通用文件加密工具 |

### 字体

| 软件包 | 说明 |
|--------|------|
| `noto-fonts-cjk` | 中文字体包 |

### 容器与虚拟化

| 软件包 | 说明 |
|--------|------|
| `podman` | 容器引擎（优先选择） |
| `fuse-overlayfs` | Podman 依赖（不使用 Podman 可跳过） |
| `docker` | 容器引擎（备选） |
| `qemu` | 虚拟机 |
| `qemu-ui-curses` | QEMU 终端模式 UI |
| `qemu-ui-sdl` | QEMU 图形窗口，支持原生 Wayland |
| `qemu-ui-opengl` | QEMU OpenGL 显示支持 |

### 窗口管理器 (Wayland)

| 软件包 | 说明 |
|--------|------|
| `niri` | 卷轴式平铺窗口管理器，提供原生截图 |
| `umbriel` | 可选，支持按工作区切换滚动、堆叠、二分和主从布局 |
| `noctalia` | 两种合成器共用的桌面 Shell，提供区域截图和标注 |
| `greetd`、`noctalia-greeter` | 可选图形登录方案，需单独配置 |
| `flatpak` | 沙箱应用管理 |

### Wayland 组件

| 软件包 | 说明 |
|--------|------|
| `xdg-desktop-portal` | 桌面门户服务 |
| `xdg-desktop-portal-gtk` | GTK 后端（文件选择器等功能依赖） |
| `gnome-keyring` | 密钥环与 Secret portal 后端 |
| `xwayland-satellite` | Niri 依赖的 XWayland 支持 |
| `chafa` | 终端图片查看器 |
| `wl-clipboard` | Wayland 剪切板 |
| `wtype` | Wayland 键盘模拟器 |

### 音频与蓝牙

| 软件包 | 说明 |
|--------|------|
| `pipewire` | 多媒体服务 |
| `pipewire-audio` | 音频设备和蓝牙音频支持 |
| `pipewire-pulse` | 为使用 PulseAudio 接口的应用提供兼容服务 |
| `pipewire-alsa` | 将 ALSA 应用的默认音频输出接入 PipeWire |
| `wireplumber` | 管理音频设备、默认输出和路由 |
| `bluez` | 蓝牙系统服务 |

从 PulseAudio 迁移时，先检查是否安装了 `pulseaudio-bluetooth`。如果它阻止替换 `pulseaudio`，先卸载该扩展，再安装清单中的音频包。安装时确认用 `pipewire-pulse` 替换 `pulseaudio`，注销后重新登录，用 `wpctl status` 检查输出设备。

`cctl restore archlinux` 只安装软件包。有蓝牙控制器的设备还需要启用服务：

```bash
sudo systemctl enable --now bluetooth.service
```

### 输入法

| 软件包 | 说明 |
|--------|------|
| `fcitx5` | 输入法框架 |
| `wowtype-core` | 自带词库的拼音和双拼引擎，提供 `wowtype-config` |
| `python-gobject`、`gtk4`、`libadwaita` | WowType 图形设置依赖 |
| `fcitx5-qt` | Qt 支持 |
| `fcitx5-gtk` | GTK 支持 |

已安装 WowType 的设备可通过 `wowtype-config` 打开设置，图形界面需要 `python-gobject`、`gtk4` 和 `libadwaita`。使用 systemd XDG 自启动的设备执行 `cctl apply fcitx5` 后，运行 `systemctl --user daemon-reload` 和 `systemctl --user restart app-org.fcitx.Fcitx5@autostart.service`。托盘的“配置”会在该服务内打开 WowType，缺少 `wowtype-config` 时跳过重定向。

`cctl apply fcitx5` 管理 `~/.config/fcitx5/config` 和 `~/.config/fcitx5/profile`，默认只启用 WowType。引擎设置 `conf/wowtype.conf` 和个人词库不随仓库分发。

Umbriel 和 Niri 保留 `XMODIFIERS=@im=fcitx` 供 XWayland 使用。原生 Wayland 应用优先使用合成器的输入法协议，不要全局设置 `GTK_IM_MODULE` 和 `QT_IM_MODULE`。旧的 `fcitx5-cn-meta` 会安装 `/etc/profile.d/fcitx5.sh`，升级已有环境时需要单独移除该元包，注销后重新登录使会话环境生效。

### 浏览器

| 软件包 | 说明 |
|--------|------|
| `firefox` | 浏览器（资源占用较 Chrome 低） |
| `google-chrome` | Chrome 浏览器（AUR） |

### 代理工具

| 软件包 | 说明 |
|--------|------|
| `mihomo-bin` | AUR 中的 Mihomo 上游二进制包，提供 `mihomo` |

### AUR 包管理器

| 软件包 | 说明 |
|--------|------|
| `paru` | AUR 包管理器（Rust 实现，优先使用） |
| `yay` | AUR 包管理器（Go 实现，可选备选） |

---

## 其他注意事项

### 配置 age 加密工具

安装 age：

```bash
sudo pacman -S age
```

首次配置时生成原生 age 密钥：

```bash
mkdir -p ~/.config/age
chmod 700 ~/.config/age
age-keygen -o ~/.config/age/keys.txt
chmod 600 ~/.config/age/keys.txt
```

age 是独立于具体应用的通用工具。多台设备使用同一套密钥时，通过密码管理器或
离线介质安全复制 `keys.txt`，切勿将私钥或明文敏感数据提交到配置仓库。需要同步
加密数据时，建议使用独立的私密数据仓库。

### NetworkManager 使用 iwd 作为 WiFi 后端

推荐组合：由 NetworkManager 统一管理网络连接，WiFi 后端切换为 iwd。这样桌面环境、`nmcli`、`nmtui` 等工具仍然走 NetworkManager，但底层无线连接由 iwd 处理。

安装必要包：

```bash
sudo pacman -S networkmanager iwd
```

创建 NetworkManager 配置：

```bash
sudo mkdir -p /etc/NetworkManager/conf.d
sudoedit /etc/NetworkManager/conf.d/wifi_backend.conf
```

写入以下内容：

```ini
[device]
wifi.backend=iwd
```

启用 NetworkManager：

```bash
sudo systemctl enable --now NetworkManager.service
sudo systemctl restart NetworkManager.service
```

如果之前启用了独立的 `wpa_supplicant` 或 `iwd` 服务，建议停用，避免多个网络管理服务同时接管 WiFi：

```bash
sudo systemctl disable --now wpa_supplicant.service
sudo systemctl disable --now iwd.service
```

之后使用 NetworkManager 管理连接：

```bash
nmcli device wifi list
nmtui
```

### XWayland 及 Java 程序的环境变量

启动程序时携带环境变量，或写入 `/etc/environment`（不建议直接写入，会污染全局环境）：

```ini
GDK_SCALE=1                      # 缩放
XCURSOR_SIZE=24                  # 光标大小
XMODIFIERS=@im=fcitx             # 输入法
_JAVA_AWT_WM_NONREPARENTING=1    # Java 应用配置
```

### 安装 Chrome 浏览器

```bash
paru -S google-chrome              # AUR
flatpak install com.google.Chrome  # Flatpak
```

### Typora 安装与主题配置

Typora 可通过 AUR 安装：

```bash
paru -S typora-free
```

`cctl apply typora` 会将 `.config/Typora/themes/opencode.css` 复制到 `~/.config/Typora/themes/`，启动 Typora 后可在菜单 `主题 → opencode` 中切换。

### 安装 Mihomo 网络代理服务

基线指定 `mihomo-bin`，无需为此添加 archlinuxcn。已启用 archlinuxcn 的机器可以保留该仓库，安装时核对包名，避免选成冲突的 `mihomo`。迁移前先确认能通过独立连接管理机器并准备原包，切换后及时执行 `cctl apply mihomo`，检查服务和 TUN。包版本由各机更新，基线不锁定版本。

先在本机准备订阅补丁 `~/.config/mihomo/config.yaml.patch`，不要把私人订阅写入仓库。执行 `cctl apply mihomo` 部署配置并检查服务。仍有订阅占位符时，脚本跳过服务管理。

- `mihomo-bin` 自带的服务默认读取 `/etc/mihomo`。脚本通过 `/etc/systemd/system/mihomo.service.d/40-cctl.conf` 启用动态用户，加载部署目录中的配置凭据，将 Web UI 和 Country.mmdb 只读挂载到私有状态目录。每台机器只使用一个用户的配置，开机时需能访问其家目录。
- 兼容 archlinuxcn 的 `mihomo` 服务。该版本通过 `/usr/lib/mihomo/start` 加载凭据和 `clash-geoip` 的数据库。切换至 `mihomo-bin` 后，脚本识别旧的受管覆盖项并替换，保留其他自定义项。
- 服务已经用 `-d` 直接读取该目录时，脚本只检查配置，保留现有启动方式。其他服务布局或没有 systemd 时仅部署文件。遇到内容不同的同名覆盖项时停止，由用户核对。
- 动态用户服务通过 `mihomo -t` 校验后才会安装覆盖项。首次接管已运行的服务、覆盖项新装或配置摘要变化时会重启，远程连接可能短暂中断。摘要保存在 `${XDG_STATE_HOME:-~/.local/state}/cctl/mihomo.sha256`。配置未变且服务正常运行时不重复提权或重启。
- 已启用但停止的动态用户服务会启动。首次启用或手动停用后需要重新启用时，运行 `~/.config/mihomo/install-mihomo-service.sh`。系统操作优先使用 `pkexec`，缺少时使用 `sudo`。
- `~/.config/mihomo/uninstall-mihomo-service.sh` 只在覆盖项匹配时停止并禁用服务、移除该覆盖项。保留用户配置和发行版服务文件。

### XWayland 应用在高分屏下模糊

XWayland 仅在整数倍缩放下才能清晰显示。两种方案：

- **方案一**：设置整数倍缩放，但字体会非常小。
- **方案二**：使用多显示器，XWayland 应用运行在普通分辨率显示器上（缩放 = 1）。但可能导致光标偏移（显示位置与实际位置不符），大多数 WM 有此问题，KDE 不受影响。

### XWayland 应用中 Fcitx5 候选框大小异常

编辑 `~/.Xresources`，新增以下行后重启（或用 `xrdb -merge ~/.Xresources` 重新加载）：

```Xresources
Xft.dpi=192
```

### Wayland 文件选择器

Niri 使用 GTK 后端提供文件选择器。确认已安装并部署对应配置：

```bash
sudo pacman -S xdg-desktop-portal-gtk
cctl apply xdg-desktop-portal
systemctl --user restart xdg-desktop-portal.service
```

### 登录管理器与密钥环

安装 `polkit-gnome` 和 `gnome-keyring`。两者都已列入 Arch 软件包清单。运行 `cctl apply niri` 部署 Niri 配置，身份验证代理会在下次启动 Niri 时运行。

默认可以从 TTY 启动。需要图形登录时，单独安装 `noctalia-greeter` 和 `greetd`。备份现有配置，再参照 [greetd 模板](asset/greetd/config.toml) 设置 `/etc/greetd/config.toml`。将[外观模板](asset/greetd/greeter.toml) 放到 `/var/lib/noctalia-greeter/greeter.toml`，将选定的背景复制为同目录的 `wallpaper.png`，确保 greeter 用户可读。用户名、上次登录会话、显示器布局和缩放留给本机。验证 `noctalia-greeter sessions` 后再选择是否切换登录服务。

密码登录时若要自动解锁密钥环，TTY 检查 `/etc/pam.d/login`，greetd 检查 `/etc/pam.d/greetd`。若尚无对应条目，在 `auth include system-local-login` 和 `session include system-local-login` 之后分别添加下面两行。Login 密钥环应使用与系统登录相同的密码。

```text
auth       optional    pam_gnome_keyring.so
session    optional    pam_gnome_keyring.so auto_start
```

Secret Service 的 D-Bus 启动配置由 `gnome-keyring` 软件包提供，位于 `/usr/share/dbus-1/services/org.freedesktop.secrets.service`。

### Wayland 会话中的 Secret Portal

部分桌面应用会通过 xdg-desktop-portal 的 Secret 接口保存登录凭据。如果 Niri 会话没有可用的 Secret portal，应用可能每次启动都要求重新登录。

安装 `gnome-keyring`，它同时提供 `org.freedesktop.secrets` 服务和 `gnome-keyring` Secret portal 后端：

```bash
sudo pacman -S gnome-keyring
```

仓库中的 `.config/xdg-desktop-portal/niri-portals.conf` 指定 Niri 会话使用 GTK 作为默认 portal，并使用 gnome-keyring 处理 Secret 接口：

```ini
[preferred]
default=gtk
org.freedesktop.impl.portal.Settings=gtk
org.freedesktop.impl.portal.FileChooser=gtk
org.freedesktop.impl.portal.Secret=gnome-keyring
```

使用 `niri-session` 或 `start-umbriel` 启动桌面。Umbriel 的 `umbriel-portals.conf` 优先使用 Umbriel 后端，文件选择和外观交给 GTK，密钥交给 GNOME Keyring。

修改配置后重启 Niri 会话，或重启用户级 portal 服务：

```bash
systemctl --user restart xdg-desktop-portal.service
```

### 可选应用：Linux Passkey

这套步骤适用于 Niri 下使用 Firefox 将 Linux Passkey 作为虚拟 USB 安全密钥。先完成上文的 Niri 身份验证和密钥环配置，并用 TTY 密码重新登录，使 Login 密钥环解锁。Linux Passkey 直接通过 Secret Service 读取加密主密钥，该用法无需浏览器扩展或 Secret Portal。

从 AUR 安装 `linux-passkey`。安装方式见 [Linux Passkey 上游文档](https://github.com/HaythmKenway/Linux-Passkey#install)。

```bash
paru -S linux-passkey
printf 'uhid\n' | sudo tee /etc/modules-load.d/linux-passkey.conf
sudo modprobe uhid
systemctl --user daemon-reload
systemctl --user enable --now linux-passkey.service
```

安装后退出到 TTY，用密码重新登录并启动 Niri，让软件包的 udev 规则为本地会话授予设备权限。如果 `modprobe uhid` 提示找不到模块，并且系统刚更新过内核，先重启进入已安装的新内核。用以下命令检查设备权限和服务日志。

```bash
getfacl /dev/uhid
journalctl --user -u linux-passkey.service -b --no-pager
```

当前用户应对 `/dev/uhid` 有读写权限，服务日志应显示虚拟 FIDO 设备已创建。在 Firefox 中打开 [WebAuthn 测试页](https://webauthn.io/)，选择「安全密钥」注册一个测试凭据，再用它登录一次。

### 桌面用户 DBus 使用 Polkit 认证

在 `/etc/polkit-1/rules.d/49-nopasswd-global.rules` 中添加（将 `yunus` 替换为实际用户名）：

```javascript
polkit.addRule(function(action, subject) {
    if (subject.isInGroup("yunus")) {
        return polkit.Result.YES;
    }
});
```

### Podman 报错 "kernel does not support overlay fs"

安装 `fuse-overlayfs` 即可。

### Electron 应用启用 Wayland 及输入法

优先检查应用文档、包装脚本或发行包说明中是否提供了 flags 配置方式。常见形式包括 `~/.config/*-flags.conf`，但这不是 Electron/Chromium 通用规范，只有应用明确支持时才会读取。

可用下面的方式静态检查启动脚本是否读取 flags 文件：

```bash
file "$(command -v example)"
sed -n '1,120p' "$(command -v example)"
```

如果确认支持，将应用文档指定的 flags 配置文件写入：

```conf
--ozone-platform=wayland
--enable-wayland-ime
--wayland-text-input-version=3
```

如果应用没有文档支持、没有包装脚本读取配置文件，或配置文件方式实际无效，再使用用户级 `.desktop` 文件覆盖系统启动项作为兜底方案。

复制系统 desktop 文件到用户目录后修改：

```bash
cp /usr/share/applications/example.desktop ~/.local/share/applications/example-wayland.desktop
```

将 `Exec=` 改为类似下面的形式，注意参数放在 `%U`、`%u`、`%F`、`%f` 之前：

```
Exec=/usr/bin/example --ozone-platform=wayland --enable-wayland-ime --wayland-text-input-version=3 %U
```

注意：

- `--wayland-text-input-version` 需要显式指定版本号。fcitx5 在 KDE/Plasma Wayland 下通常使用 `3`。
- `--ozone-platform-hint=auto` 只表示自动选择平台；输入法异常时，用 `--ozone-platform=wayland` 强制走原生 Wayland 更容易排查。
- 要求 Electron/Chromium runtime 支持 Wayland IME。部分应用使用自带定制 runtime，升级后可能回归；此时可临时退回 XWayland，并依赖 `XMODIFIERS=@im=fcitx` 等输入法环境变量。
- 例如 Mihomo Party 文档说明会读取 `~/.config/mihomo-party/mihomo-party-flags.conf`；AUR `feishu-bin` 的 `/usr/bin/feishu` 会读取 `~/.config/feishu-flags.conf`；AUR `typora` 的 `/usr/bin/typora` 会读取 `~/.config/typora-flags.conf`。
