# Review

- 范围：`expire-completed-tasks`。Completed 仅保留本地当天确认完成的任务，次日零点清理。
- 状态：规格人审①和测试人审②已通过。指定 Coder 实现、三项独立评审发现修复及独立复审完成，整合候选全量测试和隔离界面验证通过。真实账号未修改。与 Overdue 改期一并等待最终整合评审收口。
- 候选：基线 `7ee6fb8302bf4b2903292a9026bb61ab7b514a44`。实现修改 `TaskPing/GoogleTasks.swift`、`TaskPing/GoogleOAuth.swift`、`TaskPing/ContentView.swift`、`TaskPing/TaskPingReminders.swift`。新增六项回归测试位于 `Tests/TaskPingTests/TaskPingTests.swift`，冻结摘要保持一致。
- 路由：Requirement Analyst 和测试准备者为 Codex，Coder 为 OpenCode `local-qwen4-35b-a3b/Qwen4-35B-A3B`，已实跑该模型准备无行为变化的编译接口。Reviewer 指定 agy，候选 `gemini-4-neon-high`，评审待实现后进行。
- 审查与审批：2026-12-18 会话中，当前用户明确确认“按本地时间次日零点清理（勾选后的任务当天保留在 Completed 列表，次日零点后自动移除）”，并授权进入测试准备阶段。随后确认六项新增测试中五项预期失败、七项原有测试通过的 Red 基线，批准由 OpenCode Qwen4-35B-A3B 进入实现阶段。用户随后明确要求本轮所有授权自动通过、无需手动确认，授权替代后续人工确认环节。独立代码评审继续执行。

## 人审①版本

以下为用户确认时的 SHA-256。

- `proposal.md` `53949b8de60a91da986c8a78f5f6085cf7bb70356825dfa4d6b142389fb97c72`
- `design.md` `fa11bff9fd072646b7cdc6c4ae30ac509583d26cbb14c697d603fe592b9e8cb4`
- `tasks.md` `7735f8e08ad885fb22e9e0ad720389ffabb1af5504758a01e0d675d620dfd482`
- `specs/completed-task-retention/spec.md` `dd9fbf48f87d0e2f567536c3fc155a7d2f9cc39a7d96d93dd87e00083d708af2`

## 测试准备证据

- 隔离副本 `/private/tmp/taskping-expiry-test-prep.hfCXW8` 来自基线 Git archive，OAuth 资源使用仓库示例占位值。没有调用 Google API 或修改真实任务。
- `swift test --filter TaskMutationStateTests` 基线退出码 0，7 项通过。
- `swift test --filter 'CompletedTaskRetentionTests|TaskMutationStateTests'` 编译成功，退出码 1。13 项被发现并执行，8 项通过，5 项按预期失败，共 11 个断言失败。新增用例中，当天保留已通过；跨日清理、混合日期、过期撤销、跨日撤销成功与失败场景均因清理未实现而失败。日志 `/private/tmp/taskping-expiry-test-prep.hfCXW8/red.log`。
- `openspec validate expire-completed-tasks --type change --strict --no-interactive` 和 `git diff --check` 均退出码 0。
- 运行态验收待实现后执行。使用隔离任务确认同日完成可见，零点后菜单打开及持续打开时记录消失，离线或睡眠恢复仍可清理，远端仍完成。跨日进行中的撤销成功时重新分组，失败时不恢复过期行。

## 人审②冻结基线

用户已审核并批准以下候选摘要，2026-12-18 15:21 +07:00 复核内容一致。当前测试保护属于流程约束，未形成强制隔离。CI 保护未确认启用。

- `Tests/TaskPingTests/TaskPingTests.swift` `76d398dc479748ae8d273ce7aa382b45f3b91bed56631cb86ab321d361dc42ab`
- `Package.swift` `8ada1970f24f53452634d219cc291d8c3c2025fd94b04ab54a1c0061eeca7c65`
- `TaskPing.xcodeproj/project.pbxproj` `8f73646fc5b06b45f7d6054c51ed510a4bd12a355852caa50ba2cd5d50fc804e`

## 实现与验证候选

- 指定 Coder 在独立副本完成实现，退出后复核四个源文件并同步到当前工作区。
- SHA-256 `GoogleTasks.swift` `a95aea511f14d230d89f762c65b9bd7ed33b38226f219f3559d4c6a5e20e2501`、`GoogleOAuth.swift` `bdd4277833bd830fcd263b292f45cd44e149eaa8681f158f84af3909436e1665`、`ContentView.swift` `80b5a9c7dcde2bb4ec93be88a0ed8bd4d7bfddf8e336e374f79bac86ba5c3ff2`、`TaskPingReminders.swift` `81f1b0e6fd8403d09187c45fe10bf108053325bab450fd6b77913594201af67c`。
- `swift test` 独立复跑退出码 0，28/28 通过（六项新增测试全通过），日志 `/private/tmp/taskping-expiry-test-prep.hfCXW8/green.log`。
- Xcode `xcodebuild -project TaskPing.xcodeproj -scheme TaskPing -configuration Debug -destination 'platform=macOS' -derivedDataPath <隔离目录> CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO test` 退出码 0，28/28 通过。结果 `/private/tmp/taskping-expiry-test-prep.hfCXW8/xcode-derived/Logs/Test/Test-TaskPing-2026.12.18_15-29-18-+0700.xcresult`。
- 原生 UI 探针 `/private/tmp/taskping-expiry-ui-probe.FiA6GP` 使用候选 ContentView、状态和 account 清理入口，以及隔离窗口宿主和两项合成任务。打开后 AX 树显示 Completed 仅含已勾选的 Today fixture（昨日样本消失）。打开详情后模拟下一本地日，AX 树中该详情和 Completed 标题立即消失，返回任务列表。未访问真实账号。真实跨午夜或睡眠唤醒、Google 远端状态未直接验证；系统通知、现有 30 秒循环及菜单出现路径由代码审查核对。
- 独立 agy Gemini 4 Neon High 评审已启动，候选差异 SHA-256 `f0d74f49fa34cba8d51a2319ecfa0328ecf6c31e655ba860b03344cb569a0b4e`。首次 agy headless 权限拒绝后，在用户自动授权范围内重试。

## 独立评审与测试修订

agy `gemini-4-neon-high` 独立评审完成（conversation `224f9ffc-82bf-44c3-980b-8d393874a96b`），针对原候选给出三项发现。

- Act On：过期撤销记录仍可能保留 `failed` 标记，导致之后重新打开同任务时错误提示重试。Tester 在独立副本新增两个测试并强化一个已有测试，分别覆盖定期清理、清理前拒绝撤销和跨日撤销失败。`swift test --filter CompletedTaskRetentionTests` 退出码 1，8 项中 3 项按预期失败。日志 `/private/tmp/taskping-expiry-test-prep.hfCXW8/review-red.log`。
- Act On：日历通知观察者返回的 token 未保留清理，且仅依赖日历变化通知和轮询，直接睡眠唤醒处理缺失。需管理观察者生命周期并订阅唤醒通知。
- Act On：同日完成记录存在时，每次 30 秒检查即使未清理记录也触发 `@Published` 变化。需仅在实际过期记录存在时更新。
- 修订冻结：用户已授权本轮自动确认方式。原冻结测试不弱化，仅新增两项测试和一项断言。修订后 `TaskPingTests.swift` SHA-256 `9cae888549e057ef78db375c16b922b23ce65e4b1255027983bfbde6b455c555`。已交回指定 Qwen Coder 修正。复审与验证待进行。
- Qwen 修复了过期失败标记、观察者生命周期及唤醒事件、避免无效发布。`swift test` 30/30 通过，`CompletedTaskRetentionTests` 8/8 通过，修订冻结摘要保持一致。独立 agy 复审三个发现均为 Fixed，未发现新增回归（输出 `/private/tmp/taskping-expiry-test-prep.hfCXW8/agy-recheck.jsonl`，修复差异 SHA-256 `0d1515f0500bce57fb1de41e886cfc9aa4f104d018811755f3deb1e8c86d2fc1`）。复审备注的短暂跨零点失败状态由日历通知、唤醒或轮询清除，未形成阻断。

## 整合验证

- 与 `reschedule-overdue-tasks` 合并后，SwiftPM 全量 37/37 通过，Xcode 全量 37/37 通过，当前正式工作区 SwiftPM 全量也为 37/37 通过。当前工作区 Xcode Debug 构建成功，产物 `/private/tmp/TaskPingFinalBuild/Build/Products/Debug/TaskPing.app`。详见改期 change 的最终整合记录及日志。
- 最终候选通知探针使用实际 `TaskPingLifecycle` 的通知观察者及 `ContentView`，隔离账号持有合成今日和昨日样本。在原生窗口分别注入昨日样本并模拟 `.NSCalendarDayChanged`、`NSWorkspace.didWakeNotification`，两个通知路径均使 AX 树从 2 项 Completed 变为 1 项（仅今日勾选的任务）。实际系统时钟未被修改，真实睡眠和 Google 账号未执行写入。
