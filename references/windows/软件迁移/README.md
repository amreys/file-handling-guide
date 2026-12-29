# 软件迁移卡片

本目录提供常见 Windows 软件各组成部分的迁移能力与依据。卡片是**参考知识**，不是本机记录，也不写死本机路径。

## 使用方法

- 先按 `软件.md` 的推导规则判软件本体归属；卡片只补充“某软件的缓存/配置/备份能否迁、怎么迁”。
- 卡片仅用于常见软件；没有卡片的软件按推导规则处理，不因缺卡就编造路径。
- 每个字段必须注明证据来源：`official`（官方文档/官方设置）、`tested`（本机实测）、`clue`（网络教程线索）、`derived`（推导）。
- 没有官方依据时标 `unknown` 并推导，不得把网络教程当作确定结论。

## 字段

```json
{
  "app": "软件名",
  "platform": "Windows",
  "updated": "YYYY-MM-DD",
  "evidence": "official | tested | clue | derived",
  "components": [
    {
      "name": "program",
      "vendor_default": "厂商默认位置或行为",
      "migration_method": "official_setting | env_var | symlink | manual_copy | none | unknown",
      "migratable": true,
      "risk": "low | medium | high",
      "details": "具体做法",
      "verify": "如何验证",
      "rollback": "如何回滚",
      "source": "官方文档/测试/教程链接或说明"
    }
  ]
}
```

## 卡片清单

- [`WPS.md`](WPS.md)
- [`Snipaste.md`](Snipaste.md)
- [`VSCode.md`](VSCode.md)

## 边界

- 本目录不记录本机路径；本机实际路径与状态见 Restore\恢复清单\ 下的本机现状文件（不入库，占位名，非仓库文件）。
- 软件版本或厂商行为变化时，以官方文档为准；卡片过期应标注 `unknown`，不沿用旧结论。
- 迁移前必须关闭软件、确认无占用；写死路径或注册表强绑定的一律 `none`。
