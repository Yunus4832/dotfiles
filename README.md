# dotfiles

配置文件仓库。仓库是配置的唯一来源：修改仓库中的文件，再部署到程序配置目录。部署后的手工修改是临时的，下次部署会被覆盖。

Vim 配置以近期 Vim 9.2 为维护基线，要求包含 `+terminal`；完整配置还需要原生补全与菜单边框功能，并在启动入口统一检查。`lvim` 是无插件的轻量配置，不作为旧版本兼容配置。非滚动发行版建议编译安装近期版本及配套 runtime。完整配置保留 coc／原生补全、fzf／原生选择器及 Python、剪贴板等环境适配，不再维护 ctrlp、AutoComplPop 等旧版回退。

## 快速开始

```bash
git clone https://github.com/yunus/dotfiles.git ~/dotfiles
cd ~/dotfiles
./bin/cctl ls
./bin/cctl apply vim
```

`cctl` 是配置管理脚本。配置部署可在不同发行版上运行。系统有 pacman 时，会检查配置项的依赖包；缺少依赖时显示包名及安装命令，并跳过该项。没有 pacman 时不检查这些包名。

## 命令

```bash
./bin/cctl ls                                # 列出配置项
./bin/cctl apply foot                        # 部署指定的通用配置项
./bin/cctl update foot                       # apply 的别名；仓库 → 配置目录
./bin/cctl apply vim                         # 部署到 ~/.config/vim
./bin/cctl apply --all                       # 部署全部注册的配置项
./bin/cctl restore archlinux                 # Arch 系用 pacman/paru 安装基础软件包
./bin/cctl restore oh-my-zsh                 # 使用仓库附带脚本安装 Oh My Zsh
./bin/cctl add NAME SOURCE [TARGET] [PACKAGE...]
./bin/cctl hook NAME pre|post SCRIPT         # 注册应用前或应用后的脚本
./bin/cctl hook NAME pre|post --remove       # 取消对应的 hook
./bin/cctl remove NAME                       # 从仓库移除配置项及其源文件，不删除已部署文件
./bin/cctl push 'Update configurations'      # 提交并推送
./bin/cctl pull                              # 拉取远端变更
./bin/cctl compact                           # 压缩为一个提交并强制推送
```

## 安装命令与补全

```bash
./bin/cctl install                        # 建立 ~/.local/bin/cctl 软链接
source <(cctl cmp zsh)                    # 在当前 zsh 会话启用补全
cctl uninstall                            # 删除安装的入口，保留配置仓库
```

也可用 `--system` 安装到 `/usr/local/bin`，或用 `install --copy` 放置指向当前仓库的启动器。安装会替换目标位置已有的入口；卸载只会自动移除指向当前仓库的入口。安装后仓库应保持在原路径；从任意目录运行时，`cctl` 会根据入口定位仓库。若 `~/.local/bin` 不在 `PATH` 中，需将它加入 shell 的 `PATH`。

`add` 按部署目标相对于 HOME 的位置组织仓库副本：`~/.config/foo` 对应 `.config/foo`，`~/.local/share/foo` 对应 `.local/share/foo`。直接位于 HOME 的文件，以及 HOME 之外的目标，放到以注册名称命名的目录；例如名称为 `mygit` 的 `~/.gitconfig` 存为 `mygit/.gitconfig`，`/etc/example.conf` 可存为 `example/example.conf`。目录会保留其子目录和隐藏文件。已有配置的注册信息位于 `.cctl/entries`，格式为 `名称|仓库路径|部署目标|逗号分隔的依赖包|前置 hook|后置 hook|sctl 补丁 ID`。

例如，`cctl add myapp ~/.config/myapp/config.toml myapp` 注册单个文件；`cctl add widgets ~/.config/widgets widgets` 注册目录。省略 `TARGET` 时，使用 `SOURCE` 当前的绝对路径作为部署目标（HOME 下记为 `~/...`）。如果需要不同的目标，可显式填写绝对路径或以 `~/` 开头的路径。仓库内的源文件必须显式填写目标；仓库目标路径已存在时也会拒绝添加。`add` 只保存到仓库，不会立即部署。重复使用同一个名称可以追加文件或目录，目标路径不能重复或互相包含。

### 一个配置项管理多个路径

例如，以下两行共同组成 `fcitx5` 配置项，每行仍使用原来的七列格式。

```text
fcitx5|.local/share/fcitx5/themes|~/.local/share/fcitx5/themes|fcitx5|||
fcitx5|.config/fcitx5/conf/classicui.conf|~/.config/fcitx5/conf/classicui.conf|fcitx5|||
```

- `cctl ls` 每个名称显示一行，后续各列为目标路径，以制表符分隔。
- `cctl apply fcitx5` 先检查整组源路径、hook 和软件包依赖，再按注册顺序逐个部署。每个目标独立应用本地补丁和对应的 sctl 补丁。运行中出错会停止该组，已成功的目标保留更改。单文件失败时恢复该文件，目录和 hook 的副作用不会自动回滚。
- `cctl update` 与 `apply` 行为相同。`--all` 按名称首次出现的顺序部署，每组一次。
- `cctl remove fcitx5` 会移除整组注册记录和仓库内对应的源文件，保留已部署文件。仅需拆出单个路径时，可直接编辑 `.cctl/entries` 中对应行的名称。

### Niri 会话语言

`cctl apply niri` 部署 `~/.config/niri/` 和 `~/.config/systemd/user/niri.service.d/environment.conf`。首次部署或修改服务配置后运行 `systemctl --user daemon-reload`。下次从 SDDM 选择 Niri 或从 TTY 运行 `niri-session` 时，服务会读取 `~/.config/niri/environment.conf`，并在启动前将指定的语言变量同步到 systemd 用户管理器和 D-Bus。直接运行 `niri` 或 `niri --session` 会绕过该服务。

切换桌面前请先注销。用户管理器和已有的 tmux 服务可能跨会话存活，注销不保证重置所有进程的环境。

### Noctalia 5 桌面配置

Niri 默认启动 Noctalia 和 polkit-gnome。Arch 上先安装 `noctalia`、`niri`、`rofi` 和 `polkit-gnome`，再运行 `cctl apply wallpapers rofi noctalia niri`。首次部署后运行 `systemctl --user daemon-reload`，重新登录 Niri。无需额外启用 Noctalia 自启动服务。

`Mod+D` 打开 Rofi，`Mod+Shift+Q` 调用 Noctalia 锁屏，音量、静音、麦克风和亮度按键使用 Noctalia IPC。保留 swaylock 和 swayidle 作为备用方案，待 dongzhi 实机验证锁屏与唤醒后再决定是否移除。两者不与 Noctalia 重复启动。

`F1` 调用 Noctalia，选区后进入标注界面。Niri 原生截图保留三个快捷键，`Print` 打开截图界面，`Ctrl+Print` 截取当前屏幕，`Alt+Print` 截取当前窗口。

- `config.toml` 管理深色主题、居中面板、通知、壁纸和锁屏，色板在 `palettes/RoundedGray.json`。
- `bar.toml` 管理通栏布局和组件。`idle.toml` 设置空闲 30 分钟锁屏、35 分钟熄屏，不自动挂起。休眠前锁屏单独由 `lock_before_suspend` 控制，当前值为 `false`。
- 只同步 `~/.config/noctalia/` 中的公共设置。图形界面写入的 `~/.local/state/noctalia/settings.toml` 优先级更高。保留各机的显示器布局、壁纸选择、位置和指纹设置，不把该文件或历史记录加入仓库。

### Niri 显示器布局

Niri 26.04 起，公共配置可选加载本机的 `~/.config/niri/outputs.kdl`。文件不存在时保留自动检测，重载时可能有缺少可选文件的警告。不要将这个文件放入仓库。迁移旧配置时，先将本机实际使用的 `output` 块复制到该文件，再将只包含显示器设置的 `config.kdl.patch` 移出部署目录。

用 `niri msg outputs` 查看屏幕信息，按需手动维护 `~/.config/niri/outputs.kdl`。修改后用 `niri validate` 检查，移走该文件即可恢复自动检测。

`cctl hook` 将脚本复制到 `.cctl/hooks/` 并注册到配置项。脚本的参数、执行顺序、失败行为和示例见 [Hook 编写协议](docs/hooks.md)。

`cctl apply vim` 将配置和 vim-plug 部署到 `~/.config/vim`。如果设置了其他 `XDG_CONFIG_HOME`，Vim 会在该目录下查找 `vim/vimrc`，可在 `.cctl/entries` 中把部署目标填写为对应的路径。从旧布局迁移时，备份并移开旧的 `~/.vimrc` 或 `~/.vim/vimrc`，它们的加载优先级更高。Vim 读取 XDG 的 `vimrc` 后会用该目录查找用户运行文件，旧 `~/.vim/` 中自己添加的语法、文件类型检测或其他运行文件也应迁过去。若有 `~/.vimrc.patch`，把补丁迁到新配置目录并将补丁内的目标文件改为 `vimrc`。进 Vim 后用 `:PlugInstall` 安装插件，用 `:PlugUpdate` 更新。vim-plug 在此布局下默认把插件放在配置目录里的 `plugged/`，重新部署配置会保留该目录。

`restore` 与配置部署分离，只运行 `.cctl/restore/` 下对应的脚本，并使用 `asset/同名目录/` 中的资产；发行版判断由脚本自行完成，新增脚本的约定见 [Restore 脚本协议](docs/restore.md)。`cctl restore archlinux` 仅支持 Arch Linux 及 Arch 系发行版，使用 pacman 或 paru 安装 `asset/archlinux/packages` 中的软件包。将来可通过独立脚本增加 Debian 等发行版的还原操作。`cctl restore oh-my-zsh` 不依赖发行版，缺少 Oh My Zsh 时运行 `asset/oh-my-zsh/oh-my-zsh-install.sh`；安装时保留现有 `.zshrc`，也不会切换默认 shell。之后可用 `cctl apply zsh` 部署仓库的 `.zshrc`。

目录配置部署会覆盖仓库管理的文件，保留目标目录中的其他文件，包括 `*.patch`；复制后应用补丁。单个文件配置会替换目标文件，失败时恢复原文件。可选的 `sctl` ID 会调用 `sctl get` 解密补丁并应用。目录补丁可使用相对于配置目录的路径（如 `config`），也可带目录名前缀（如 `niri/config.kdl`）；文件补丁使用文件名。

`mihomo` 的后置 hook 只在目标目录缺少 `ui/index.html` 时从 `ui.tar.gz` 解压；已有 UI 会保留，避免覆盖其运行时文件。

`pull` 要求工作区干净，只执行快进更新。本地和远端历史分叉时会停止，请用 Git 检查并处理。`compact` 要求本地与远端提交一致，并用 `--force-with-lease` 推送改写后的历史。

## 包含的配置

| 类别     | 软件                 | 说明                         |
|----------|----------------------|------------------------------|
| Shell    | `zsh`                | oh-my-zsh 配置               |
| 编辑器   | `vim`                | 插件化配置                   |
| 终端复用 | `tmux`               | 终端会话管理                 |
| 版本管理 | `git`                | 全局 Git 配置                |
| WM       | `niri`               | Wayland 卷轴式平铺窗口管理器 |
| 桌面     | `noctalia`           | Niri 默认桌面 Shell          |
| 启动器   | `rofi`               | 程序启动器                   |
| 终端     | `foot`               | 轻量终端模拟器               |
| 锁屏     | `swaylock`           | 备用锁屏工具                 |
| 空闲     | `swayidle`           | 备用空闲管理器               |
| 代理     | `mihomo`             | 网络代理                     |
| 笔记     | `typora`             | Markdown 编辑器主题          |
| 其他     | `xdg-desktop-portal` | 桌面门户配置                 |
| 其他     | `user-dirs`          | XDG 用户目录配置             |

## 软件安装参考

[`archlinux-install.md`](archlinux-install.md) 记录了完整的软件包列表与配置注意事项。
