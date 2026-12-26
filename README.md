# file-layout-guide-v3

文件落点管理 Skill：帮助 AI 判断文件或软件**应该放哪、现在在哪、是否适合迁移或清理**，并约束实际操作的边界。

> 这是给人阅读的项目介绍。AI 使用时应以 [SKILL.md](SKILL.md) 及其引用的细则为准。

## 适用场景

- **查**：核对文件、软件、版本和真实路径；不把规范路径误当成当前路径。
- **增**：根据文件用途给出一级落点和完整路径。
- **改**：评估迁移、改名和整理的恢复成本。
- **删**：说明清理依据与后果；未经明确同意不删除。

例如：“这个安装包该放哪？”“某软件现在装在哪里？”“这个目录能清理吗？”

本 Skill 主要解决**文件落点与整理**问题，不负责 Git 仓库内部结构、软件本身的功能或报错。Windows 规则较完整；Linux 和 Android 的细则以仓库现有文件为准。

## 安装与使用

将**整个目录**放入支持 Agent Skills 的工具所指定的技能目录，保留 `SKILL.md`、`references/` 等相对目录结构。不同工具的安装位置和启用方式不同，请参照该工具的文档。

提问时尽量说明具体对象和用途；若问“现在在哪”，还需在实际设备上核查，而不能只套用规范路径。路径示例并不保证与你的设备一致。

## 目录结构

| 路径 | 作用 |
| --- | --- |
| [`SKILL.md`](SKILL.md) | 入口、适用范围与核心边界 |
| [`references/actions/`](references/actions/) | 查、增、改、删的动作细则 |
| [`references/windows/`](references/windows/)、[`references/linux/`](references/linux/)、[`references/android/`](references/android/) | 平台路径规则 |
| [`config/`](config/) | 盘位映射配置 |
| [`scripts/`](scripts/) | 辅助与校验脚本 |
| [`tests/`](tests/) | 回归与验收材料 |
| [`CHANGELOG.md`](CHANGELOG.md) | 版本变更 |

## 安全边界

Skill 对敏感路径和文件内容读取有严格约束；删除、覆盖、外发、运行安装器等操作不能仅凭一句建议自动执行。具体判据和例外以 [`SKILL.md`](SKILL.md) 为准。

公开或分享此仓库前，请自行复核配置、测试材料和 Git 提交历史中是否含有不希望公开的信息。
