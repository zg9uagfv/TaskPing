# Verification Checklist

冻结候选前使用。本清单是测试准备产物；Gate ② 通过后冻结，任何断言或步骤变化都要重过②。

## 环境与隔离

- macOS 27.2.1、Xcode 27.2、Swift 6.4.2；系统代理 `127.0.0.1:12334` 可用。
- 使用独立 Google 账号，且该账号在 Google Tasks 中准备：今天到期未完成任务、昨天到期任务、明天到期任务、已完成任务；至少两个今天到期任务用于串行化检查。
- 本地 `TaskPing/GoogleOAuthClientSecret.txt` 已配置；账号已登录 TaskPing 且 Keychain 有 refresh token。
- 每次验证前后用 Google Tasks API 直接读取对应任务的 `status`，作为远端事实来源；日志中的 token、Authorization 头和任务正文必须脱敏。

## 场景

| ID | 操作 | 预期结果 | 证据 |
| --- | --- | --- | --- |
| V1 完成成功 | 对今天到期未完成任务点击完成 | 写入 `status=completed`；确认后从今日清单消失；Google Tasks 端为 completed | 菜单前后截图、API 返回状态 |
| V2 写入失败 | 断开代理或网络后点击完成 | 任务保留在清单，显示失败与重试；不显示完成成功；恢复网络后重试成功 | 错误状态截图、API 未变更的记录 |
| V3 重复完成 | 对同一任务快速连续点击完成 | 只产生一次远程写请求；清单状态不闪烁或重复 | 代理请求计数或 mock 记录 |
| V4 撤销成功 | 完成本地任务后点击撤销 | 写入 `status=needsAction`；确认后任务回到今日清单；不再提供撤销入口 | 前后截图、API 状态 |
| V5 撤销失败 | 完成本地任务后断网点击撤销 | 任务仍隐藏，显示失败与重试；不声称远端已恢复；恢复网络重试后成功 | 错误截图、API 仍为 completed |
| V6 令牌过期 | 使访问令牌失效后执行完成 | 强制刷新一次并重试一次；成功后无需用户再次登录；只刷新一次 | Keychain 与代理日志摘要 |
| V7 重启后无撤销 | 完成任务后重启应用 | 该任务无撤销入口；远端仍为 completed | 重启前后截图 |

## 自动化测试（Gate ② 冻结后、实现前先写）

新增 `TaskPingTests` 测试目标（Xcode target + SwiftPM test target），以下测试先于生产实现写入：

| ID | 测试对象 | 断言 |
| --- | --- | --- |
| A1 | `GoogleTasksClient` PATCH 请求构造 | 注入的 mock 执行器收到一次请求；方法为 PATCH，路径为 `/tasks/v1/lists/{listID}/tasks/{taskID}`，body 为 `{"status":"completed"}` 或 `{"status":"needsAction"}`，Authorization 为 `Bearer <token>` |
| A2 | 完成/撤销状态模型（纯类型，不依赖 UI） | 进行中重复完成只产生一次动作；成功后任务从今日清单移除并记录撤销；失败后任务保留且处于可重试状态；撤销成功后移除记录；新建状态实例没有撤销记录 |
| A3 | 401 刷新重试 | mock 首次返回 401、刷新成功、重试成功时只发生一次刷新与两次写请求；第二次仍 401 时不再刷新，状态为失败 |
| A4 | 构建检查 | `swift test` 与 `xcodebuild ... test` 退出码为 0 |

Red 判定：测试文件语法正确、依赖可用，实现前唯一失败原因是生产 API/行为尚不存在（missing symbol 或断言不成立），属于「预期行为尚未实现」。语法错误、找不到测试目标或依赖缺失不算有效 Red，必须先修复测试本身。

菜单栏弹出面板本身仍无法用当前自动化工具稳定点击，V1–V7 保留人工运行态证据：截图/文字记录、直接调用 Google Tasks API 的远端状态、构建命令退出码、Keychain 条目存在性检查。自动化测试不替代运行态验证。

## 冻结记录

- 冻结前 SHA-256 由 `review.md` 记录；冻结后修改本文件须重过 Gate ②。
- 实现完成后按同一清单对冻结候选逐项执行，未通过项不得勾选或宣称完成。
