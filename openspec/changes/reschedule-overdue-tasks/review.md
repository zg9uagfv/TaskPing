# Review

- 范围：`reschedule-overdue-tasks`。为 Overdue 任务增加日期与提醒时间编辑，支持现有完成操作并进入 Completed。
- 状态：用户于 2026-12-18 会话中明确选择方案一，到期日期同步 Google Tasks，具体时间保存在任务现有 HH:mm 提醒标签中。用户随后明确批准按完整编辑规则进入测试准备。独立副本 `/private/tmp/taskping-overdue-test-prep.pN6yKx` 已完成 Red、冻结、编码、整合修复及原生界面验证，正式工作区全量测试与构建通过，最终独立 agy 评审进行中。
- 候选：`7ee6fb8`。另有独立 `expire-completed-tasks` 变更正在准备测试。
- 验证：已只读核对现有 Overdue 任务勾选完成、Google Tasks 写回和 HH:mm 提醒标签逻辑，并核对 Google Tasks 官方字段及 PATCH 文档。`openspec validate reschedule-overdue-tasks --type change --strict --no-interactive` 退出码 0，四项规划材料齐全。尚未实现或测试本需求。
- 审查与审批：人审①已通过。用户随后明确授权本轮所有授权自动通过、无需手动确认，故测试基线由 Codex 核对并按此授权冻结，后续审批同样采用用户指定替代方式。涉及远端任务数据修改，仍需独立评审与验证证据。

## 人审①版本

- `proposal.md` SHA-256 `d0c256e01b2b79e7b8281c3aa17f5079f23a3e060efbcab25bc607b31624cb45`
- `design.md` SHA-256 `9b2fd877cbb40d886ebd922aa3242a32e7404de098a1c3adafe24f37a5fdc38a`
- `tasks.md` SHA-256 `11671e3292c8520ee6227152742e8f9c87cbd30ff34257a698ef52d45cba5076`
- `specs/overdue-task-rescheduling/spec.md` SHA-256 `f9ff72fe5d0484480199c623e68ce2c582319e5961e675e66242747544f09d42`

## 测试准备与冻结

- 指定 OpenCode `local-qwen4-35b-a3b/Qwen4-35B-A3B` 已在隔离副本准备无业务逻辑的编译接口。测试文件由 Codex 准备，后同步至正式 `Tests/TaskPingTests/OverdueReschedulingTests.swift`。初始无业务逻辑的接口差异保存在隔离副本的 `test-seam.patch`。
- `swift test` 初始隔离副本退出码 1，29 项执行、22 项原有通过，7 项新增按预期失败，共 18 个失败断言。日志 `/private/tmp/taskping-overdue-test-prep.pN6yKx/red-all.log`。
- 整合跨日清理候选、加入 Xcode 测试文件后，`swift test` 退出码 1，35 项执行、28 项原有（含新通过的跨日清理用例）通过，7 项新增按预期失败，共 18 个失败断言。日志 `/private/tmp/taskping-overdue-test-prep.pN6yKx/red-integrated.log`。关键失败为未发送预期 PATCH、拒绝写回未返回错误、同任务写入协调尚未实现。
- 测试覆盖本地日期边界、今日/未来任务分组及提醒、标题优先更新、备注标签更新、无标签添加、只改日期、服务器拒绝与同任务写入互斥/重试。UI 编辑、运行态和真实隔离账号验收尚待实现后进行。
- 冻结摘要（SHA-256）：`Tests/TaskPingTests/OverdueReschedulingTests.swift` `c7ff2940e7541728d85ffce17161a620c2314a95cb4b394e12d0e674ce3ea00f`，`Tests/TaskPingTests/TaskPingTests.swift` `76d398dc479748ae8d273ce7aa382b45f3b91bed56631cb86ab321d361dc42ab`，`Package.swift` `8ada1970f24f53452634d219cc291d8c3c2025fd94b04ab54a1c0061eeca7c65`，`TaskPing.xcodeproj/project.pbxproj` `20d0f06ea3e55bda2a8960d4cff71bfdec7920f99e32c1cd0634e20321fa8474`。测试保护为流程约束，未形成强制隔离。

## 实现进展

- 指定 Qwen Coder 已实现局部 PATCH、共享提醒标签解析、写入互斥和刷新版本保护、原生编辑器及中英文文案。首轮 `swift test` 和 `xcodebuild test` 均为 35/35 通过，日志 `green-swift.log`、`green-xcode.log`（隔离副本目录）。未修改冻结测试及配置。
- 跨日清理独立评审要求加强既有测试，已在用户授权的受控修订流程下整合。新版 `TaskPingTests.swift` SHA-256 `9cae888549e057ef78db375c16b922b23ce65e4b1255027983bfbde6b455c555`。Overdue 新增测试及测试配置摘要不变。整合后 `swift test` 37/37 通过。
- Codex 核对编辑器发现可选时间需要明确修改意图、保存期间的输入及返回状态需要保护、旧编辑请求不应关闭新的编辑器，已派回 Qwen 做进一步修正。尚未实际操作远端账号。

## 最终整合候选与证据

- Qwen 完成修正：可选时间默认不修改、原标签相同则省略文本字段、同步快照保存参数、保存中禁用日期和时间、不关闭不同任务的新编辑器，并简化共享标签范围提取。37 项测试通过，冻结测试摘要保持一致。
- 候选基线 `7ee6fb8302bf4b2903292a9026bb61ab7b514a44`，源文件 SHA-256 `GoogleTasks.swift` `929181eb6869e648a6b9d92650260d60ecda5551b4a0b010e4b30a201b0efffd`、`GoogleOAuth.swift` `555803679a22c7f4c4786c03f1de210fa60dfd6651da90bf46dfc657bf18437f`、`ContentView.swift` `e2a3933cb4bacd006207c12395c95952aca3c0fbd3313a5ccb222decf8d3e947`、`TaskPingReminders.swift` `b2faadac2bf73828a31379e44473598d08538750ae2f26e420e3676b6a219387`、中文资源 `a3dc2037b5cbb603230e3080b1292a1b7cca809cae588e7c36c1cae86dca046e`。源差异 `final-review.diff` SHA-256 `797304a8936404a01968333fc73fe8609e021c63882a83d749277b204e064c98`。
- 隔离候选 `swift test` 退出码 0、37/37 通过（`final-swift.log`）；Xcode 全量测试 退出码 0、37/37 通过（`final-xcode.log` 和 `final-xcode/Logs/Test/Test-TaskPing-2026.12.18_15-52-29-+0700.xcresult`）。当前工作区 `swift test` 37/37 通过（`workspace-swift.log`），Xcode Debug 构建成功（`workspace-xcode-build.log`），App `/private/tmp/TaskPingFinalBuild/Build/Products/Debug/TaskPing.app`。日志均位于上述隔离副本目录。正式工作区缺少的本地、Git 忽略的 OAuth 资源已从用户现有工程复用；外部模型和测试探针只收到示例占位资源。
- 原生 UI 探针 `/private/tmp/taskping-overdue-ui-probe.2vgRoC` 使用实际编辑器、账号状态及 PATCH 组装逻辑，仅注入合成任务和模拟 HTTP 执行器。初始 Overdue 显示 Report 09:00，打开编辑器显示 12/17/2026 和默认不修改时间。调整日期至 1/17/2027、启用时间修改并由 09:00 改至 10:00。第一次模拟 503 后保留日期时间草稿及重试错误，第二次保存模拟成功后返回列表，未来任务从 Overdue 消失并显示 `Task rescheduled`。真实隔离 Google 账号未配置，因此未声称验证真实服务写回。
- agy `gemini-4-neon-high` 终审长差异推理超出预算并超时（`agy-final.jsonl`）。改用 agy `gemini-4-neon-medium` 聚焦独立复审，结果 Approved (within tested scope)，未发现实质性缺陷，日志 `agy-final-focused.jsonl`。实际远端服务尚未验证。
- Codex 在交付复核时确认：改期失败后退出编辑器，现有通用 `failed` 标记会使勾选框提示再次勾选以重试，实际动作却是完成任务。已派回 OpenCode `local-qwen4-35b-a3b/Qwen4-35B-A3B` 修正该状态与提示：在 `TaskMutationState` 中引入 `FailureKind`（`.status` / `.reschedule`）并保留 `isFailed(_:)` 兼容既有冻结测试；`TaskRow` 仅在 `.status` 失败时为勾选框提供“再次勾选以重试”提示及独立 Retry 标签，在 `.reschedule` 失败时改为通过可点击的改期按钮呈现橙色 Retry 标签与无障碍重试提示，并补齐中文本地化文案。
- 修正后源文件 SHA-256：`GoogleTasks.swift` `fa100bb68fa00b50d8ecf161999bc7f529f87d75f798a9eec3fc54a7727386b3`、`ContentView.swift` `cd1431433017ea85d4842618a589e8e4bcb4fbb464468ab3f99e250ebd106779`、中文资源 `56ae8aae3cc3afe5c8bbda14c8992e0d09263e60ecf93b80fa1fa17934e43ccc`（其余源文件与全部冻结测试/工程配置摘要未变化）。
- 复跑验证：工作区 `swift test` 退出码 0、37/37 通过；`xcodebuild -project TaskPing.xcodeproj -scheme TaskPing -configuration Debug -derivedDataPath /private/tmp/TaskPingFinalBuild CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO build` 退出码 0（`** BUILD SUCCEEDED **`，含 `Localizable.strings` 校验通过）。agy 独立复核本次增量差异，未发现实质性缺陷（Approved within tested scope；真实隔离 Google 账号及远端 API 写回仍未验证）。


## 范围扩展修订（全部未完成任务 Open + Overdue）

- 状态：用户要求将日期与提醒时间编辑扩展至所有未完成任务（`Open` 今日待办 + `Overdue` 逾期未完成，`Completed` 仍只保留撤销完成），并确认在当前活动 change 上修订。已更新四项规划材料并通过 `openspec validate reschedule-overdue-tasks --type change --strict --no-interactive`（退出码 0）。
- 候选基线：`28651c7`（已推送至 `origin/zg9uagfv/run-app`），修订规格提交 `8f63ddc`。
- 审批①（修订版）：已通过。2026-12-18 用户在本会话中回复“通过”确认以下四个修订版规划文件（与 `8f63ddc` 一致）；注：审批证据为聊天确认，无外部审批系统。
- 修订版规格摘要（SHA-256）：
  - `proposal.md` `a31a09e40a60e4168a80256ed46f157af3fe61f471820c4748380d4c48550305`
  - `design.md` `1b5c38185a962f41e755c1d571f4ad6a8885c302c719e23fe92847dcbede3104`
  - `tasks.md` `3124ec7b34eee1ab6640e51388d7b13f239906e7b74454b24d668a27c7916733`
  - `specs/overdue-task-rescheduling/spec.md` `9716c0687c6eb11f89086718baa66f9c2d538ef8076e1aa076994751aac415c4`

### 范围扩展实现、独立评审与最终验证（2026-12-18）

- 路由说明：本机 OpenCode 为 `v2.0.20`，未配置 `local-qwen4-35b-a3b/Qwen4-35B-A3B` 私网端点；按 `docs/agents/workflow.md` / `setup.md` 回退顺序由 agy 执行测试准备与实现，不向未授权云端免费模型外发代码，并由未参与实现的独立评审者（Codex 只读审查 + agy 独立 `pro` 只读子 Agent）分别审查。
- 测试准备与冻结（4.2）：
  - 先在 `ContentView.swift` 提取无行为变化的 `ContentView.taskListSections(tasks:undoableTasks:on:language:)` 编译接口，在 `Tests/TaskPingTests/OverdueReschedulingTests.swift` 新增 5 项回归测试（Open+Overdue 可改期且 Completed 不可改期、今日任务同日改时间留在 Open 并更新调度、今日任务改未来消失并在未来日期调度、今日任务改过去移入 Overdue 且不触发今日提醒、`FailureKind` 区分 `.reschedule` 与 `.status`）。
  - 初始有效 Red：`swift test --scratch-path /private/tmp/taskping-reschedule-all-swiftpm` 执行 42 项、0 警告、仅 `testTaskListSectionsOfferReschedulingForOpenAndOverdueOnly` 按预期失败（`Open` 的 `allowsRescheduling` 为 `false`），日志 `/private/tmp/taskping-reschedule-all-red.log`；首版冻结 SHA-256 `Tests/TaskPingTests/OverdueReschedulingTests.swift` `f532ae3668b9c3ec6e7b5b183036aacc08f7c0fe50020db97b06615c2eb16f7a`。
- 实现与首轮独立评审（4.3 / 4.4）：
  - `ContentView.swift` 为 `.open` 分组启用 `allowsRescheduling: true`（保持 `.overdue` 为 `true`、`.completed` 为 `false`），并将私有编辑器重命名为 `TaskRescheduleEditor`。首轮 `swift test` 与 `xcodebuild test`（`/private/tmp/taskping-reschedule-all-tests.xcresult`）均通过 42/42。
  - Codex 独立只读审查（日志 `/private/tmp/taskping-reschedule-all-codex-review.log`）返回 **Approved**，0 个 `Act On`，提出 2 项 `Consider`（补充各分组任务成员断言及 `GoogleOAuthClient`/原生编辑器覆盖）。
  - agy 独立只读子 Agent（conversation `1931e077-2855-4fe5-941c-1f9d7ef518c3`，`pro`）返回 **Changes Requested**，发现 1 项 `Act On` 缺陷：`GoogleOAuthClient.rescheduleTask` 与 `write` 仅捕获 `GoogleTasksWritebackError.unauthorized`，未捕获令牌刷新被撤销（HTTP 400/401）时 `refreshAccessToken` 抛出的 `GoogleOAuthError.authorizationDenied`，且 `refreshAccessToken` 未清零 `hasStoredSession`，导致授权失效后 `signInContent` 隐藏重新登录按钮。
- 缺陷修复、受控测试修订与独立复核：
  - 按受控修订流程在不弱化任何既有测试的前提下补充 3 项回归用例及分组任务成员断言，先复现 `testAuthorizationDeniedDuringRescheduleOrStatusWriteExposesSignIn` 的有效 Red（45 项中 1 项/6 断言失败，日志 `/private/tmp/taskping-reschedule-all-auth-red.log`），再冻结新版 `Tests/TaskPingTests/OverdueReschedulingTests.swift`（SHA-256 `5332b00ab0586471e0aa128fa93601f3bf675a4bcc4e0efce57caaae55d39508`）。测试保护为流程约束，未形成强制隔离。
  - 修复 `TaskPing/GoogleOAuth.swift`：`requiresReauthentication(for:)` 统一识别 `GoogleTasksWritebackError.unauthorized` 与 `GoogleOAuthError.authorizationDenied`，`handleRescheduleError` / `handleStatusWriteError` 重置 `isSignedIn = false`、`hasStoredSession = false` 并提示 `"Authorization expired. Sign in again."`；`refreshAccessToken` 在 400/401 删除 Keychain 时同步清空 `accessToken` 与 `hasStoredSession`。同步为 `ContentView.TaskListSection` 增加显式 `Sendable` 并为 `TaskRow` 的 `Retry` 标签补充 `.fixedSize()`。
  - agy 独立评审子 Agent（`1931e077-2855-4fe5-941c-1f9d7ef518c3`）复核最终代码与测试，确认 `Act On` 缺陷已修复（Fixed），无新增回归，结论更新为 **Approved**（0 `Act On`）。
- 最终候选与验证证据（基于 `8f63ddc` 的未提交工作树，源码+测试差异 SHA-256 `22858c8f8e069834017b775a8194d20ef7bbba90e03c3a5b587ed45a03ced7c7`）：
  - `TaskPing/ContentView.swift` `f8313371839b9892c73bff6c179d53009dcb545a4e83b8a1aa1e0e6e84b2522b`
  - `TaskPing/GoogleOAuth.swift` `1eea15facd5c5d5577fd98d311d44530cfa1bf8e24838be7432446e0a6506374`
  - `Tests/TaskPingTests/OverdueReschedulingTests.swift` `5332b00ab0586471e0aa128fa93601f3bf675a4bcc4e0efce57caaae55d39508`
  - `Tests/TaskPingTests/TaskPingTests.swift` `9cae888549e057ef78db375c16b922b23ce65e4b1255027983bfbde6b455c555`（未改动）
  - `Package.swift` `8ada1970f24f53452634d219cc291d8c3c2025fd94b04ab54a1c0061eeca7c65`（未改动）
  - `TaskPing.xcodeproj/project.pbxproj` `20d0f06ea3e55bda2a8960d4cff71bfdec7920f99e32c1cd0634e20321fa8474`（未改动）
  - `swift test --scratch-path /private/tmp/taskping-reschedule-all-swiftpm`：退出码 0，45/45 通过（日志 `/private/tmp/taskping-reschedule-all-final-swift.log`）。
  - `xcodebuild -quiet -project TaskPing.xcodeproj -scheme TaskPing -configuration Debug -destination 'platform=macOS' -derivedDataPath /private/tmp/taskping-reschedule-all-xcode -resultBundlePath /private/tmp/taskping-reschedule-all-final.xcresult CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO test`：退出码 0，xcresult 确认 45/45 通过、0 失败、0 跳过、0 运行时警告（日志 `/private/tmp/taskping-reschedule-all-final-xcode.log`）。
  - `openspec validate reschedule-overdue-tasks --type change --strict --no-interactive`、`plutil -lint TaskPing/zh-Hans.lproj/Localizable.strings TaskPing/Resources/Info.plist`、`git diff --check` 均退出码 0。
- 剩余与未验证范围：`3.2` 真实隔离 Google 账号 API 写回与实机提醒验证尚未执行；最终人审③、主规格归档、Git 提交与推送均待明确授权。
