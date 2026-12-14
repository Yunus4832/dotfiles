---
name: manage-dotfiles
description: 管理当前 dotfiles 仓库。添加、修改、移除或部署用户配置，维护 cctl 注册项、依赖、hook 和补丁，或同步仓库时使用。
---

# 管理 dotfiles

- 从仓库根目录运行 `./bin/cctl ls`，再查 [.cctl/entries](../../../.cctl/entries) 确认源文件、目标、依赖、hook 和可选的 sctl 补丁 ID。以仓库内的文件作为配置源。
- 用 `./bin/cctl add NAME SOURCE [TARGET] [PACKAGE...]` 收录现有配置。同名追加路径，默认部署目标是源文件当前路径。用引号保留目标中的 `~/`。收录目录前，检查其中有无缓存、运行数据或明文凭据。
- 用 `./bin/cctl apply NAME` 按注册顺序部署同名的所有路径。目录部署覆盖受管文件、保留其他文件，并应用目标旁的本地补丁及可选的 sctl 补丁。用 `./bin/cctl remove NAME` 移除整组注册项和仓库副本，已部署文件仍留在目标位置。
- 查看 [README](../../../README.md) 了解部署行为，查看 [hook 协议](../../../docs/hooks.md) 或 [restore 协议](../../../docs/restore.md) 处理专门任务。Arch 基础包清单位于 `asset/archlinux/packages`。
- `./bin/cctl push [MESSAGE]` 会暂存整个工作树并推送当前分支。执行前检查 `git status --short` 和拟提交的内容，确认范围与用户要求一致。

## 私有配置

将可公开的基础配置留在这里，将带凭据的私有覆盖保存为由 sctl 管理的加密补丁。在本机的 `~/secret` 仓库中查阅 `.agents/skills/manage-sctl-secrets/SKILL.md`。注册项的第七列可以填写 sctl 补丁 ID，部署时 cctl 会请求 sctl 解密并应用该补丁。修改基础配置后，用对应的补丁验证其仍可应用。
