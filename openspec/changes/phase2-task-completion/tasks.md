# Tasks

规格人审①通过前不执行以下实现与验证任务。当前状态见 [review.md](review.md)。

## 1. Test preparation

- [ ] 1.1 为完成成功、写入失败、重复完成、撤销成功、撤销失败、令牌过期重试、重启后无撤销七个场景写隔离账号验证清单，并登记到 `review.md`。验证：`review.md` 含场景清单与 Gate 2 人审②记录；未实现业务代码前清单已存在。
- [ ] 1.2 新增 `TaskPingTests` 测试目标，并按 `verification-checklist.md` 的 A1–A3 先写失败测试。验证：`swift test` 与 `xcodebuild ... test` 执行时失败原因仅为生产 API/行为尚不存在，不是语法错误、缺依赖或未发现测试；失败证据写入 `review.md`。

## 2. Google Tasks writeback

- [ ] 2.1 在 `GoogleTasksClient` 增加按 list ID + task ID 发送 `PATCH` 与 `{"status": ...}` 的纯函数，支持超时与可注入的请求执行器。验证：用独立 harness 指向本地 mock 服务，断言方法、路径、请求体和 Authorization 头；不依赖真实账号。
- [ ] 2.2 在 `GoogleOAuthClient` 增加 complete/undo 操作，取有效令牌并在 401 时强制刷新后只重试一次。验证：隔离账号下访问令牌过期时完成操作仍成功，且只发生一次刷新；结果写入 `review.md`。

## 3. Menu bar behavior

- [ ] 3.1 在 `ContentView` 为今日任务增加完成按钮、撤销入口、进行中状态、失败与重试入口。验证：逐项手动执行成功、失败、重试场景并记录脱敏截图或文字证据。
- [ ] 3.2 按 list ID + task ID 串行化同一任务的完成/撤销，撤销记录仅在本次进程内有效。验证：快速重复点击只产生一次 PATCH；完成并撤销后不再出现撤销入口；重启应用后无撤销入口。

## 4. Integration verification

- [ ] 4.1 用隔离 Google 账号执行 1.1 的全部场景，并核对 Google Tasks 端状态与菜单显示一致。验证：`review.md` 记录命令、退出码、脱敏证据与未验证范围；全部写入停止后对冻结候选重跑构建。

## Workflow follow-up

- 规格人审①：未通过前不进入实现。
- 测试人审②：冻结验证清单与断言后记录保护能力。
- 独立代码审查与人审③：持久化数据变更必需，缺少时不放行。
- Director 同步主规格与归档；提交、推送分别核对授权。
