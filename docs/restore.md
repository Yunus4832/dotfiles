# cctl Restore 脚本协议

`cctl restore NAME` 查找 `.cctl/restore/NAME.sh` 和 `asset/NAME/`，只运行对应的脚本。它不读取配置项注册表，不复制配置文件，也不执行 apply hook。`cctl apply --all` 不运行 restore 脚本。

脚本由 Bash 启动，`$1` 是仓库根目录的绝对路径，`$2` 是 `asset/NAME/` 的绝对路径。脚本继承调用者的环境、标准输出和标准错误；返回非零状态表示还原失败。名称只能包含字母、数字、点、下划线和连字符，且必须以字母或数字开头。

新增操作时，创建 `.cctl/restore/NAME.sh`，并把它用到的清单、安装脚本等文件放进 `asset/NAME/`。脚本自行判断适用的发行版和所需命令；`cctl restore` 入口不判断发行版。建议脚本使用 `set -euo pipefail`，并在重复执行时安全地跳过已经完成的步骤。`archlinux.sh` 读取 `asset/archlinux/packages`；将来可增加 `debian.sh` 和 `asset/debian/`。`oh-my-zsh.sh` 调用 `asset/oh-my-zsh/oh-my-zsh-install.sh`。

## Arch Linux 部分还原

基础清单包含 .NET SDK、OpenJDK 21、Clang 和 CMake。Rider、Android SDK、NDK、模拟器及 .NET Android 工作负载按需单独安装。还原只补齐缺失的依赖，不锁定版本，也不会卸载清单外的软件。

清单默认安装 `vim`。已安装的 `gvim` 提供 `vim`，还原和配置依赖检查都认可它。已有任一版本时保留原版。

先用 sudo pacman 安装官方仓库包，再用 paru 处理其余包。某组批量失败时，逐个尝试该组仍缺少的包。拒绝批量安装会进入逐包确认，按 Ctrl-C 可中止。没有 paru 时仍可还原官方包。

本次暂时略过指定包可用 `CCTL_RESTORE_SKIP="dtach fcitx5-cn-meta" cctl restore archlinux`。包名用空格分隔。此选项只排除直接安装目标，其他包仍可能依赖它们。

正常执行到末尾时，脚本重新检查清单，将仍缺少的包（含主动跳过的包）逐行写入 `${XDG_STATE_HOME:-~/.local/state}/cctl/archlinux-skipped` 并返回 1。全部满足时清空记录并返回 0。记录只供查看，下次直接执行 `cctl restore archlinux` 会重试缺包。
