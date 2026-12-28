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
./bin/cctl ls                                     # 终端中按组对齐，管道中输出 TSV
./bin/cctl ls --pretty                            # 强制使用分组排版
./bin/cctl ls --tsv                               # 强制使用制表符分隔的原始格式
./bin/cctl apply foot                             # 部署指定的通用配置项
./bin/cctl update foot                            # apply 的别名；仓库 → 配置目录
./bin/cctl apply vim                              # 部署到 ~/.config/vim
./bin/cctl apply --all                            # 部署全部注册的配置项
./bin/cctl restore --list                         # 自动发现还原项，标记本机成功记录
./bin/cctl restore blender freecad                # 按需还原多个独立应用
./bin/cctl restore --forget blender               # 仅移除本机记录
./bin/cctl audit                                  # 只读检查清单外软件和孤儿包
./bin/cctl audit --pacman --foreign                # 查看清单外的外部包（含 AUR）
./bin/cctl audit --pacman -q | fzf -m             # 交互筛选包名，不执行卸载
./bin/cctl restore archlinux                      # Arch 系用 pacman/paru 安装基础软件包
./bin/cctl restore oh-my-zsh                      # 使用仓库附带脚本安装 Oh My Zsh
./bin/cctl add NAME SOURCE [TARGET] [PACKAGE...]
./bin/cctl hook NAME pre|post SCRIPT              # 注册应用前或应用后的脚本
./bin/cctl hook NAME pre|post --remove            # 取消对应的 hook
./bin/cctl remove NAME                            # 从仓库移除配置项及其源文件，不删除已部署文件
./bin/cctl push 'Update configurations'           # 提交并推送
./bin/cctl pull                                   # 拉取远端变更
./bin/cctl compact                                # 压缩为一个提交并强制推送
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

例如，以下三行共同组成 `fcitx5` 配置项，每行仍使用原来的七列格式。

```text
fcitx5|.local/share/fcitx5/themes|~/.local/share/fcitx5/themes|fcitx5|||
fcitx5|.config/fcitx5/conf/classicui.conf|~/.config/fcitx5/conf/classicui.conf|fcitx5|||
fcitx5|.config/systemd/user/app-org.fcitx.Fcitx5@autostart.service.d/wowtype.conf|~/.config/systemd/user/app-org.fcitx.Fcitx5@autostart.service.d/wowtype.conf|fcitx5,systemd|||
```

- `cctl ls` 在终端中按配置组对齐，每个目标路径一行。长路径优先在目录分隔符后换行，窄窗口中组名独占一行。可用 `COLUMNS=80 cctl ls --pretty` 指定显示宽度。
- 管道、重定向和 `cctl ls --tsv` 保留原始格式，每组一行，第一列为名称，后续各列为目标路径，以制表符分隔。
- `cctl apply fcitx5` 先检查整组源路径、hook 和软件包依赖，再按注册顺序逐个部署。每个目标独立应用本地补丁和对应的 sctl 补丁。运行中出错会停止该组，已成功的目标保留更改。单文件失败时恢复该文件，目录和 hook 的副作用不会自动回滚。
- `cctl update` 与 `apply` 行为相同。`--all` 按名称首次出现的顺序部署，每组一次。
- `cctl remove fcitx5` 会移除整组注册记录和仓库内对应的源文件，保留已部署文件。仅需拆出单个路径时，可直接编辑 `.cctl/entries` 中对应行的名称。

### 默认应用与 Bookokrat

Arch 还原清单包含 AUR 包 `bookokrat-bin`。安装后执行 `./bin/cctl apply bookokrat`，注册通过 Foot 打开 PDF、EPUB 和 DjVu 的桌面入口。部署时保留各设备现有的默认应用。

文件关联由各设备独立管理，`~/.config/mimeapps.list` 不进仓库。使用 Noctalia 时，先在插件管理中启用社区插件 [Default Apps](https://noctalia.dev/plugins/community/default-apps)，再执行以下命令。

```bash
./bin/cctl apply noctalia
noctalia msg config-reload
```

在 Noctalia 启动器输入 `/apps`，或在 Rofi 中搜索「默认应用」。[分类补丁](asset/noctalia/default-apps.patch) 将 Markdown、HTML 从 Code Editor 中分离，并增加 EPUB 和 DjVu。每台设备自行选择应用，部署不会修改已有文件关联。

下拉框优先通过 GIO 查询该分类下各 MIME 类型的关联应用，包括支持对应格式但设置了 `NoDisplay=true` 的程序。下拉框末尾的「选择其他应用…」可按名称或桌面文件 ID 搜索能接收文件或 URI 的程序。点击 Apply 后才写入系统设置，修改会作用于该分类下的全部格式。缺少 `python-gobject` 时回退到原插件的扫描方式。

[后置脚本](.cctl/hooks/noctalia-default-apps-post.sh) 从已安装的社区版本生成同 ID 的本地覆盖，默认位于 `~/.local/share/noctalia/plugins/default-apps/`。未安装插件时跳过。不要直接编辑生成目录。社区插件更新后重新执行以上命令。若界面仍使用旧脚本，在插件管理中停用并重新启用 Default Apps。若补丁冲突，原覆盖仍可使用。要恢复原版，移走带有 `.cctl-default-apps` 标记的覆盖目录并重载 Noctalia。下次部署时仍会重新生成。

### Yazi 与 SFTP

执行 `./bin/cctl apply yazi zsh` 后新开终端。配置按 Yazi 26.9.1 验证，连接插件还使用 Python 3.11 以上版本和 OpenSSH 客户端。

- 从 Zsh 运行 `y` 或 `y ~code`。`q` 保留终端目录，`Q` 跟随最后浏览的本地目录。
- `tt` 新建标签，`[` 和 `]` 切换，`Ctrl+C` 关闭当前标签。`Tab` 查看详情，回车进入目录或打开文件。
- Markdown 文件按扩展名匹配，回车通过 `xdg-mime` 和 `gtk-launch` 调用本机默认 Markdown 应用，启动失败时回退到 `gio open`。按 `O` 仍可选择 `$EDITOR`。
- `g p` 前往项目目录，`g d` 前往下载目录，`g D` 前往桌面，`g .` 前往 dotfiles。
- `g s` 输入 `用户@主机:端口`。有历史时按数字直连，或用 `j/k` 和回车选择。`n` 新建，`e` 编辑，`d` 移除记录。
- 已注册且匹配的服务优先使用原生标签。临时连接会打开包含本地和远程标签的 Yazi 子会话。`y` 复制，切到目标标签后按 `p` 粘贴。常见 UTF-8 文本在 64 KiB 以内可直接预览，`i` 下载到预览缓存。

每台电脑单独配置 SSH 密钥。可用 `YAZI_SFTP_KEY` 指定密钥，连接用户名为 `phone` 的服务时可用本机的 `~/.ssh/pocketsftp`。首次连接请核对服务端指纹。插件的连接前检查不能代替 SSH 会话内的主机密钥验证。

服务器别名保存在本机 `~/.config/yazi/vfs.toml`。插件把最近 9 个成功连接的地址登记到该文件的独立区段，保留手写条目。Yazi 启动时读取这些服务，新地址首次连接时仍需临时会话。用 `d` 移除历史时，对应的自动条目也会移除。历史保存在 `$XDG_STATE_HOME/yazi/sftp-recent`（默认 `~/.local/state/yazi/sftp-recent`），私钥、配对状态和历史均不随 dotfiles 分发。

### Niri 会话语言

`cctl apply niri` 部署 `~/.config/niri/` 和 `~/.config/systemd/user/niri.service.d/environment.conf`。首次部署或修改服务配置后运行 `systemctl --user daemon-reload`。下次从登录管理器选择 Niri 或从 TTY 运行 `niri-session` 时，服务会读取 `~/.config/niri/environment.conf`，并在启动前将指定的语言变量同步到 systemd 用户管理器和 D-Bus。直接运行 `niri` 或 `niri --session` 会绕过该服务。

切换桌面前请先注销。用户管理器和已有的 tmux 服务可能跨会话存活，注销不保证重置所有进程的环境。

### Umbriel 与 Niri

两种合成器独立部署，共用 Noctalia、Rofi、Foot、壁纸和 GTK 文件选择器。先执行 `cctl apply wallpapers foot foot-yazi rofi xdg-desktop-portal noctalia`。若要用 Foot + Yazi 打开目录，执行 `xdg-mime default foot-yazi.desktop inode/directory`。

| 会话 | 部署 | TTY 启动 | 本机显示器配置 |
|---|---|---|---|
| Umbriel | `cctl apply umbriel` | `start-umbriel` | `~/.config/umbriel/outputs.toml` |
| Niri | `cctl apply niri` | `niri-session` | `~/.config/niri/outputs.kdl` |

Umbriel 按需安装。部署配置不会安装合成器、切换默认会话或覆盖屏幕布局。修改用户服务配置后运行 `systemctl --user daemon-reload`。Umbriel 启动后会刷新已在运行的 Portal，以免它沿用上次会话的环境。两个会话的 Secret Portal 都指定 GNOME Keyring，已有加密数据的设备切换后端前需先备份并验证迁移。

Umbriel 中用 `Mod+T` 在滚动和堆叠布局间切换，堆叠模式下用 `Mod+Alt+←/→` 左右分屏。`Mod+Alt+S/T/D/M` 分别选择滚动、堆叠、二分和主从布局。`Mod+Ctrl+H/L` 移动整列。

### Noctalia 5 桌面配置

两种会话均启动 Noctalia 和 polkit-gnome，无需额外启用自启动服务。greetd 和 Noctalia Greeter 只提供[手动安装模板](archlinux-install.md#登录管理器与密钥环)，不随 `cctl apply` 写入系统目录。

`Mod+D` 打开 Rofi，`Mod+Shift+Q` 调用 Noctalia 锁屏，音量、静音、麦克风和亮度按键使用 Noctalia IPC。锁屏和空闲熄屏均由 Noctalia 管理。

`F1` 调用 Noctalia，选区后进入标注界面。Umbriel 的 Print 系列快捷键调用 Noctalia。Niri 原生截图保留三个快捷键，`Print` 打开截图界面，`Ctrl+Print` 截取当前屏幕，`Alt+Print` 截取当前窗口。

- `config.toml` 管理深色主题、居中面板、通知和壁纸，色板在 `palettes/RoundedGray.json`。
- `bar.toml` 管理顶部状态栏。`bottom.toml` 用第二条 Bar 实现底部全宽、左对齐的自动隐藏任务栏，显示所有屏幕的运行中应用。按工作区排列，同一工作区内的同一应用合并为一个图标，点击可轮换窗口。隐藏空工作区、编号和分组边框，关闭原生 Dock。
- 默认每个屏幕都有底栏。若只想在内屏使用底栏，在本机 `~/.config/noctalia/zz-bottom-monitors.toml` 中添加 `[bar.bottom.monitor."DP-1"]`，下一行写 `enabled = false`。把 `DP-1` 换成要隐藏底栏的外接屏接口名。该屏单独使用时也会隐藏底栏，删除这条覆盖即可恢复。
- `idle.toml` 设置空闲 30 分钟锁屏、35 分钟熄屏，不自动挂起。`lockscreen.toml` 关闭锁屏过渡动画，休眠前锁屏沿用 `lock_before_suspend = false`。
- `asset/noctalia/` 下的模板可按需复制到 `~/.config/noctalia/`。其中 `lockscreen-widgets.toml` 使用 1560×1040 逻辑尺寸的 `eDP-1`，隐藏 `DP-1` 登录框。其他设备可用 `noctalia msg lockscreen-widgets-edit` 调整。旧显卡可选 `zz-low-motion.toml` 减少动画和频谱绘制。
- GUI 写入的 `~/.local/state/noctalia/settings.toml` 优先级更高。各机的布局、位置、壁纸选择、指纹设置、密钥和历史记录均留在本地。部署后可运行 `noctalia config validate` 和 `noctalia msg config-reload`。

### Vim 代码审阅

`Space f` 打开 NERDTree，`Space vv` 打开 Fugitive，同一标签页只保留一个右侧栏。跨仓库执行 `Space vv` 时，侧栏切换到当前仓库。两种侧栏都不出现在顶部缓冲区列表中，`Space bn` 和 `Space bp` 会跳过它们。在 NERDTree 中按回车打开文件后，目录树保持可见。两个侧栏用整行高亮代替列表中的字符光标，底部提示常用按键。Git 内联补丁和搜索时恢复光标。

Git 侧栏默认 40 列，打开时按文件名长度适当加宽，最多 52 列。未跟踪、未暂存和已暂存的文件分别平铺，默认只显示文件名。不同路径的同名文件追加最短可区分的父目录，如 `README.md  [Engine.Core]`。根目录标记为 `[.]`。同一文件同时有已暂存和未暂存修改时只计一次。文件行保留原始路径，可搜索，也可用 `:echo getline(".")` 查看当前行原文。

在 Git 侧栏的文件行或内联补丁上按 `Enter` 左右比较，按 `e` 编辑工作区文件。分支和提交等行保留原生操作。Fugitive 的 `dh`（上下比较）和 `dv`（左右比较）仍然可用。两侧状态栏显示版本（工作区 `WORK`、暂存区 `INDEX` 或短提交号）、文件名、未保存标记、审阅位置和行号。在任一侧按 `Space vv` 返回原来的列表位置。侧栏内按 `=` 展开或收起内联差异，按 `q` 仅关闭侧栏，保留 Diff 视图。在编辑区执行 `:q` 时，如果当前标签页只会剩下 Git 侧栏或 NERDTree，侧栏也会关闭。

Diff 状态栏中，`F 3/12` 表示当前是变更列表中的第 3 个文件，共 12 个文件。同一路径只计一次。`Δ 2/5` 表示光标已到达当前文件的第 2 个差异块，共 5 块。位于首个差异块之前时显示 `Δ 0/5`。这些数字表示当前位置，不记录已读状态。

在 NERDTree 内按 `gd` 切换 Git 变更过滤，只显示有改动的文件及其父目录。沿用原来的树、展开状态和按键。原生 `f` 控制所有过滤器，`I` 控制隐藏文件，`R` 刷新目录及变更状态。已删除的文件通过 `Space vv` 查看。

- `Space vd` 浮窗预览光标所在的变更块，比较暂存区和当前缓冲区。长行自动折行，`j` / `k` 滚动预览，`PageUp` / `PageDown` 翻页。`Enter`、`Esc`、`q` 或再次按 `Space vd` 关闭预览，光标留在原处。
- `Space vD` 左右比较当前文件与 HEAD，Git 栏中比较选中的条目。NERDTree 内按 `d` 左右比较选中文件，按回车直接编辑。
- `Space vq` 仅关闭 Git 栏。Diff 中按 `q` 退出比较，保留侧栏。Fugitive 双栏比较优先保留工作区文件，已有窗口间的手动比较和多方合并保留全部文件窗口。
- `:Ds` 将当前编辑内容与磁盘上的已保存版本比较，`:Ds 文件路径` 与指定文件比较。完整版和轻量版均可在仓库外使用，默认上下分栏，按 `|` 切换方向。任一侧按 `q` 收起对照窗并返回原窗口，对照文件的未保存修改保留在缓冲区中。
- `Space vj` / `Space vk` 跳到下一处／上一处改动。编辑区使用 GitGutter，Diff 中可直接按 `j` / `k`，按 `gj` / `gk` 逐显示行移动。
- `Space vJ` / `Space vK` 跳到下一个／上一个变更文件。普通编辑窗口只切换文件，Git 栏或 Diff 窗口继续比较。Diff 中可直接按 `J` / `K`，按 `|` 切换分栏方向，切换文件时沿用当前方向。
- Git 栏内的审阅按列表顺序切换，包含删除项。未暂存区比较索引与工作区，已暂存区比较 HEAD 与索引。新增或删除的文件用空白侧表示缺失的版本。普通编辑或关闭 Git 栏后按路径循环，跳过删除项和二进制文件。没有 Git 栏时与 HEAD 比较。`Space ;d` 仍可打开文件选择器。

### Winc 代码审阅

Winc 为选装软件。x86_64 设备运行 `cctl restore winc` 安装或升级右侧栏补丁版 `winc-right-sidebar`，再运行 `cctl apply winc` 部署配置。已有官方版时，pacman 会提示是否替换。详见[还原说明](docs/restore.md)。

在仓库根目录运行 `winc .`，从命令面板执行 `Git: Show Uncommitted Changes` 集中查看变更。也可以用 `winc -d 旧文件 新文件` 并排比较。

`cctl apply winc` 部署 [.config/winc](.config/winc) 中的基线配置和 [Monarcula 主题](.config/winc/themes/monarcula.json)，包括 Vim 模式、字体、快捷键、模块与 Git 审阅设置。

Winc 的设置页可用于临时试验；需要长期保留的调整，应修改仓库内的 `.config/winc/config.json` 再部署。`cctl apply winc` 和 `cctl apply --all` 都会覆盖受管配置文件，但保留未受管的本地文件（例如插件和其他主题）。API Key 等私有设置不得写入公开仓库，需要时使用 sctl 加密补丁。

### 输入法与代理

`cctl apply fcitx5` 同步框架快捷键、输入法分组、主题、经典界面和 WowType 托盘配置入口。默认组仅启用 WowType，各机的双拼方案、引擎设置与个人词库留在本地。详见[输入法](archlinux-install.md#输入法)。

Mihomo 的公共规则仅为 Flathub 下载域名 `dl.flathub.org` 增加直连。各机的 `config.yaml.patch`、订阅与运行缓存不入库。

### Niri 显示器布局

Niri 26.04 起，公共配置可选加载本机的 `~/.config/niri/outputs.kdl`。文件不存在时保留自动检测，重载时可能有缺少可选文件的警告。不要将这个文件放入仓库。迁移旧配置时，先将本机实际使用的 `output` 块复制到该文件，再将只包含显示器设置的 `config.kdl.patch` 移出部署目录。

用 `niri msg outputs` 查看屏幕信息，按需手动维护 `~/.config/niri/outputs.kdl`。修改后用 `niri validate` 检查，移走该文件即可恢复自动检测。

`cctl hook` 将脚本复制到 `.cctl/hooks/` 并注册到配置项。脚本的参数、执行顺序、失败行为和示例见 [Hook 编写协议](docs/hooks.md)。

`cctl apply vim` 将配置和 vim-plug 部署到 `~/.config/vim`。如果设置了其他 `XDG_CONFIG_HOME`，Vim 会在该目录下查找 `vim/vimrc`，可在 `.cctl/entries` 中把部署目标填写为对应的路径。从旧布局迁移时，备份并移开旧的 `~/.vimrc` 或 `~/.vim/vimrc`，它们的加载优先级更高。Vim 读取 XDG 的 `vimrc` 后会用该目录查找用户运行文件，旧 `~/.vim/` 中自己添加的语法、文件类型检测或其他运行文件也应迁过去。若有 `~/.vimrc.patch`，把补丁迁到新配置目录并将补丁内的目标文件改为 `vimrc`。进 Vim 后用 `:PlugInstall` 安装插件，用 `:PlugUpdate` 更新。vim-plug 在此布局下默认把插件放在配置目录里的 `plugged/`，重新部署配置会保留该目录。

还原和配置部署分开执行。`restore` 按参数顺序运行 [对应脚本](.cctl/restore/)，由脚本判断适用的发行版。新增脚本请参阅 [Restore 脚本协议](docs/restore.md)。

- `cctl restore archlinux` 使用 pacman 和 paru 补齐 [Arch Linux 基础软件包](asset/archlinux/packages)。可用 `CCTL_RESTORE_SKIP="dtach fcitx5-cn-meta" cctl restore archlinux` 临时跳过指定包。详见[部分还原与缺包记录](docs/restore.md#arch-linux-部分还原)。
- `cctl restore oh-my-zsh` 适用于各发行版。缺少 Oh My Zsh 时运行 [安装脚本](asset/oh-my-zsh/oh-my-zsh-install.sh)，保留现有 `.zshrc` 和默认 shell。之后可用 `cctl apply zsh` 部署仓库的 `.zshrc`。

选装软件按设备单独执行还原。成功记录和审计忽略项只保存在本机，详情见[还原项协议](docs/restore.md)和[软件审计](docs/audit.md)。未管理的软件仍可能在使用，请先核对用途。

目录配置部署会覆盖仓库管理的文件，保留目标目录中的其他文件，包括 `*.patch`；复制后应用补丁。单个文件配置会替换目标文件，失败时恢复原文件。可选的 `sctl` ID 会调用 `sctl get` 解密补丁并应用。目录补丁可使用相对于配置目录的路径（如 `config`），也可带目录名前缀（如 `niri/config.kdl`）；文件补丁使用文件名。

`cctl apply mihomo` 保留已有 Web UI，缺少 `ui/index.html` 时从 `ui.tar.gz` 解压。后置脚本识别 `mihomo-bin` 和 archlinuxcn 的 `mihomo` 服务，按需配置 systemd 覆盖项。首次接管运行中的服务或配置变化时可能短暂断网。详见 [Mihomo 服务管理](archlinux-install.md#安装-mihomo-网络代理服务)。

`pull` 要求工作区干净，只执行快进更新。本地和远端历史分叉时会停止，请用 Git 检查并处理。`compact` 要求本地与远端提交一致，并用 `--force-with-lease` 推送改写后的历史。

## 包含的配置

| 类别     | 软件                 | 说明                         |
|----------|----------------------|------------------------------|
| Shell    | `zsh`                | oh-my-zsh 配置               |
| 编辑器   | `vim`                | 插件化配置                   |
| 编辑器   | `ideavim`            | JetBrains IdeaVim 配置       |
| 终端复用 | `tmux`               | 终端会话管理                 |
| 版本管理 | `git`                | 全局 Git 配置                |
| WM       | `niri`               | Wayland 卷轴式平铺窗口管理器 |
| WM       | `umbriel`            | 多布局 Wayland 合成器        |
| 桌面     | `noctalia`           | 两种会话共用的桌面 Shell     |
| 壁纸     | `wallpapers`         | 桌面壁纸                     |
| 阅读     | `bookokrat`          | 在 Foot 中打开电子书         |
| 文件管理 | `foot-yazi`          | 在 Foot 中打开 Yazi          |
| 输入法   | `fcitx5`             | 主题、候选框与配置入口       |
| 启动器   | `rofi`               | 程序启动器                   |
| 终端     | `foot`               | 轻量终端模拟器               |
| 代理     | `mihomo`             | 网络代理                     |
| 笔记     | `typora`             | Markdown 编辑器主题          |
| 其他     | `xdg-desktop-portal` | 桌面门户配置                 |
| 其他     | `user-dirs`          | XDG 用户目录配置             |

## 软件安装参考

[`archlinux-install.md`](archlinux-install.md) 记录了完整的软件包列表与配置注意事项。
