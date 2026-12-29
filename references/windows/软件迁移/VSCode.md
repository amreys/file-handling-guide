# VS Code 迁移卡片

> 证据：以官方文档为准；网络教程仅作线索，不作确定结论。

## 组件

| 组成 | 厂商默认 | 迁移方法 | 可迁移 | 风险 | 验证 | 回滚 | 来源 |
|---|---|---|---|---|---|---|---|
| 程序本体 | 用户级 `%LOCALAPPDATA%\Programs\Microsoft VS Code` 或系统级 `C:\Program Files\Microsoft VS Code` | 官方安装器可改安装目录；已装后不剪 | 有条件 | 中 | 启动正常、`code --version` | 官方卸载重装或安装器修改 | official |
| 用户配置 | `%APPDATA%\Code\User`、`%APPDATA%\Code\settings.json` | 官方启动参数 `--user-data-dir` | 可 | 低 | 关闭后检查新目录、设置生效 | 保留原目录副本并移除参数 | official |
| 扩展 | `%USERPROFILE%\.vscode\extensions` | 官方启动参数 `--extensions-dir` | 可 | 低 | `code --list-extensions` 数量一致 | 移除参数并保留原副本 | official |
| 缓存/日志 | `%APPDATA%\Code\Cache`、`%APPDATA%\Code\logs` | 官方设置或清理；可重建 | 可 | 低 | 删除后 VS Code 重建 | 无需回滚（可重建） | official / derived |

## 说明

- 程序本体与数据分开处理：本体按 `软件.md` 第 1 条（命令行常规入口）归 `Apps\Base\`；配置与扩展按判据属「数据（做事）」归 `DevData\VSCode\`。
- 迁移前必须关闭 VS Code 及所有后台进程，确认无占用。
- 优先用官方启动参数，不直接剪切 `%APPDATA%\Code`；扩展目录真实位置以 `code --extensions-dir` 现场查为准，不猜路径。
- 需要目录联接（junction）时属「只能靠联接」型，先问再动。
- 没有官方依据的项目标 `unknown`，不凭教程猜测。
