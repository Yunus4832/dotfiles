# cctl Restore 脚本协议

`cctl restore NAME...` 自动发现 `.cctl/restore/NAME.sh`，按顺序运行指定脚本。脚本可以没有对应的资产目录。它不读取配置项注册表，不复制配置文件，也不执行 apply hook。`cctl apply --all` 不运行 restore 脚本。

脚本由 Bash 启动，`$1` 是仓库根目录的绝对路径，`$2` 是 `asset/NAME/` 的绝对路径。脚本继承调用者的环境、标准输出和标准错误；返回非零状态表示还原失败。名称只能包含字母、数字、点、下划线和连字符，且必须以字母或数字开头。

新增操作时，创建 `.cctl/restore/NAME.sh`，并把它用到的清单、安装脚本等文件放进 `asset/NAME/`。脚本自行判断适用的发行版和所需命令；`cctl restore` 入口不判断发行版。建议脚本使用 `set -euo pipefail`，并在重复执行时安全地跳过已经完成的步骤。`archlinux.sh` 读取 `asset/archlinux/packages`；将来可增加 `debian.sh` 和 `asset/debian/`。`oh-my-zsh.sh` 调用 `asset/oh-my-zsh/oh-my-zsh-install.sh`。

## 独立还原项

```bash
cctl restore --list
cctl restore blender freecad
cctl restore --forget blender
```

列表第一列为名称，第二列的 `recorded` 只说明本机曾经还原成功。手动卸载后记录不会自动消失。`--forget` 只删除指定记录，不删除应用、配置或公共基线。不会根据历史记录自动重装选装软件。

命令先检查全部名称，再为每项启动独立 Bash。普通失败保留原记录，继续后面的项目，最后返回非零并列出失败项。安装成功后若后续步骤失败，不会回滚系统安装。成功时用临时文件原子替换 `${XDG_STATE_HOME:-~/.local/state}/cctl/restored/NAME`。无单独登记对象的脚本使用空文件标记成功。Arch 基线始终从仓库读取。

新增软件通常只需一个文件。例如 `.cctl/restore/blender.sh` 的全部内容为

```bash
#!/usr/bin/env bash
set -euo pipefail

restore_flatpak org.blender.Blender
```

`cctl` 将 [.cctl/lib/restore.sh](../.cctl/lib/restore.sh) 中的函数加载到子进程。直接用 `bash` 启动选装脚本不会加载这些函数。每次调用处理一个对象，多个对象可以连续调用。

| 函数 | 行为 |
|---|---|
| `restore_pacman NAME` | 用 `pacman -T` 检查提供者，缺失时执行 `sudo pacman -S --needed` |
| `restore_aur NAME` | 同样检查，缺失时由当前用户运行 paru |
| `restore_flatpak ID` | 优先识别系统安装，其次用户安装。都没有时从系统级 Flathub 安装，需先配置对应远端 |
| `restore_record directory local "$path"` | 特殊安装脚本检查成功后登记已存在的绝对目录 |
| `restore_record pacman aur NAME` | 特殊脚本自行验证后登记包，第二列也可写 `pacman` |

记录采用 `类型|来源|标识`，每行一项。脚本应负责验证实际结果。还原只登记选定的来源。Firefox 和 OpenSCAD 分别用 `firefox`、`openscad` 选择系统包，或加 `-flatpak` 选择 Flatpak。不同来源可以并存。

`rider` 优先识别 `~/Desktop/rider*`、`~/Applications/Rider*` 下带 Rider 产品标识的独立安装，否则使用 paru 安装 `rider`。`typora` 优先登记已有 `typora`，否则使用 `typora-free`。独立目录只作记录，不参与包名过滤。

Winc 已移出 Arch 基线。在 x86_64 上执行 `cctl restore winc`，从 [GitHub Releases](https://github.com/Yunus4832/winc-right-sidebar/releases/latest) 获取最新正式版，校验 SHA-256、包名和版本后用 `pacman -U` 安装。若已有官方版，由 pacman 提示是否替换。重复执行可升级，同版或更高版本会跳过下载和安装。该包不随官方软件源更新。校验和与包来自同一发布页，安装前请确认信任该仓库。

安装后用 `cctl apply winc` 部署配置。保留官方版的设备可直接部署配置，两种包都满足 `winc` 依赖。

## 常用选装项

```bash
cctl restore graphics-dev   # 一起还原 GLFW、GLM 和 OpenAL
cctl restore github-cli     # gh
cctl restore kubectl
cctl restore ttyper
```

这些还原项使用 pacman。组合项会逐个检查软件包，全部满足后才写入一份本机记录。中途失败后可直接重试，已安装的包会跳过。

`cctl restore sqlmux` 通过 paru 安装 `sqlmux-bin`，已安装时只登记本机记录。连接信息、密码和查询历史由各设备自行管理。

## Arch Linux 部分还原

基础清单显式列出日常直接使用的工具，即使其他软件已依赖它们。例如，Celluloid 用于图形界面播放，mpv 用于命令行播放，FFmpeg 用于音视频处理。其余依赖由包管理器解析。

基础清单包含 .NET SDK、OpenJDK 21、Clang 和 CMake。Rider、Android SDK、NDK、模拟器及 .NET Android 工作负载按需单独安装。还原只补齐缺失的依赖，不锁定版本，也不会卸载清单外的软件。

清单默认安装 `vim`。已安装的 `gvim` 提供 `vim`，还原和配置依赖检查都认可它。已有任一版本时保留原版。

先用 sudo pacman 安装官方仓库包，再用 paru 处理其余包。某组批量失败时，逐个尝试该组仍缺少的包。拒绝批量安装会进入逐包确认，按 Ctrl-C 可中止。没有 paru 时仍可还原官方包。

本次暂时略过指定包可用 `CCTL_RESTORE_SKIP="dtach fcitx5-cn-meta" cctl restore archlinux`。包名用空格分隔。此选项只排除直接安装目标，其他包仍可能依赖它们。

正常执行到末尾时，脚本重新检查清单，将仍缺少的包（含主动跳过的包）逐行写入 `${XDG_STATE_HOME:-~/.local/state}/cctl/archlinux-skipped` 并返回 1。全部满足时清空记录并返回 0。记录只供查看，下次直接执行 `cctl restore archlinux` 会重试缺包。

## 编辑器配置

Arch 基线安装 Vim 和 Emacs。运行 `cctl restore vim-config emacs-config` 单独部署配置，也可以只指定其中一项。`apply --all` 不包含这两项。

[vim-config.sh](../.cctl/restore/vim-config.sh) 和 [emacs-config.sh](../.cctl/restore/emacs-config.sh) 各自将对应仓库的默认分支浅克隆到临时目录，运行仓库中的 `./deploy.sh`，退出时清理临时目录。克隆失败时不会执行部署。部署失败时已写入的文件不会自动回滚。
