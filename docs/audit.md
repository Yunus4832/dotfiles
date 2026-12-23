# cctl 软件审计

`cctl audit` 查询当前环境，不写记录、不调用安装脚本、不卸载软件。输出中的清单外项目需要人工判断，可能包括工作软件、驱动或供手动安装程序使用的依赖。首次启用时，已有的选装应用还没有本机记录，确认需要后可执行对应的 [restore](restore.md) 纳入管理。

| 命令 | 范围 |
|---|---|
| `cctl audit` | 本机显式安装包、孤儿依赖，以及安装了 Flatpak 时的应用 |
| `cctl audit --pacman` | 清单外显式安装包，含 AUR 和本地安装包 |
| `cctl audit --pacman --native` | 仅查看本机同步仓库中能找到的包 |
| `cctl audit --pacman --foreign` | 仅查看同步仓库中找不到的外部包，包括常见的 AUR 包 |
| `cctl audit --orphans` | 作为依赖安装，且没有必需或可选反向依赖的包 |
| `cctl audit --flatpak` | Flatpak 应用，不包含运行时。可用 `--user` 或 `--system` 限定范围 |
| `cctl audit --all` | 在报告中额外列出本地忽略项，可与一个类别组合 |

## 来源筛选

`--pacman` 和 `--orphans` 均可搭配 `--native` 或 `--foreign`，两者互斥。省略时显示两种来源。报告的 SOURCE 列按本机 `pacman -Qnq` 的查询结果分类，无需联网。已配置的第三方同步仓库也计入 `native`。`foreign` 还可能是手动安装或已从仓库下架的包，无法据此认定最初来自 AUR。

来源分类不改变还原记录和忽略文件的写法，仍使用 `pacman|包名` 忽略。Flatpak 继续按安装范围区分。

## 判断依据

- Arch 使用 `LC_ALL=C pacman -Qi` 查询本地包，读取安装原因、反向依赖和 Provides。公共基线、配置注册表中的依赖和还原记录都计入受管范围。例如 `emacs-wayland` 提供 `emacs`，不重复列出。配置依赖不会被主动安装。
- Flatpak 按应用 ID 和安装范围匹配记录。同一应用同时安装在用户和系统时，登记其中一份不会掩盖另一份。
- `protected` 表示命中 [audit_protected](../.cctl/lib/audit.sh) 的包名规则，涵盖常见内核、引导、网络、认证、图形等组件。规则无法覆盖所有硬件、服务和用户脚本。审计不检测手动复制的程序、软件使用频率或卸载残留。

## 本机忽略项

按需创建 `${XDG_CONFIG_HOME:-~/.config}/cctl/audit-ignore`，用一行一项的纯文本精确匹配。支持空行和行首 `#` 注释。

```text
# 包名
pacman|intel-media-driver
# 任意范围的应用
flatpak|org.example.App
# 仅限指定范围
user|org.example.UserApp
system|org.example.SystemApp
```

忽略文件只影响审计，既不触发安装，也不参与仓库同步。

## 管道输出

`-q` 或 `--quiet` 只向 stdout 打印包名或应用 ID，每行一项。必须指定单一类别，Flatpak 还需指定安装范围。不能与 `--all` 同用。受保护项和忽略项都不输出。无候选时成功并输出空内容。查询出错时返回非零，诊断写到 stderr，候选清单不会部分输出。

```bash
cctl audit --pacman -q | fzf -m
cctl audit --pacman --foreign -q | fzf -m
cctl audit --orphans -q
cctl audit --flatpak --user -q
cctl audit --flatpak --system -q
```

如需卸载，建议先用 fzf 选择，再预览同一批目标。以下 Bash 示例中，取消选择或查询失败均不会调用卸载命令。

```bash
(
    set -eo pipefail
    selected=$(cctl audit --pacman -q | fzf -m)
    [[ -n $selected ]] || exit 0
    pacman -Rnsp - <<< "$selected"
    sudo pacman -Rns - <<< "$selected"
)
```

pacman 用单独的 `-` 从标准输入读取目标。`-Rns` 可能递归移除不在候选中的依赖，且不保留 .pacsave 文件。请检查事务中的完整列表，需要限制为选中包时使用 `-R`。不要直接将全部审计结果交给卸载命令。
