# Review Record

## Stage Record

- 范围为 `phase2-task-completion`。规格、设计、任务清单和冻结验证清单的 SHA-256 都与下方审批记录一致。
- 状态为已有实现，自动化测试通过。历史实现前 Red 未找到可复核证据。真实 Google 账号场景 V1–V7、独立审查和 Gate ③ 待完成。
- 候选为主检出 `main` 上的未提交改动，基线 `5f22add`。候选包含 Xcode Debug 测试配置、跨清单任务身份修复与今日任务加载修复。候选摘要见下。
- 审查与审批以详细记录为准。①通过，②清单已冻结，③待审。

### 2026-12-11 续作验证

- `openspec validate phase2-task-completion --type change --strict --no-interactive` 退出码 0。
- `swift test --scratch-path /private/tmp/taskping-resume-swiftpm` 退出码 0，10 项通过。首次在沙箱内因模块缓存写入权限失败，授权后重跑通过。
- `xcodebuild -quiet -project TaskPing.xcodeproj -scheme TaskPing -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath /private/tmp/taskping-resume-xcode -resultBundlePath /private/tmp/taskping-default-tests.xcresult CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO test` 退出码 0，xcresult 确认 10 项通过。
- `git diff --check` 退出码 0。
- 已复现并修复的问题。旧状态模型在找不到完整键时回退为按任务 ID 查询。临时 Swift 复现使用任务 ID 相同、清单 ID 不同的两个键，首次开始完成返回 true，第二次错误返回 false。复现脚本为 `/private/tmp/taskping-mutation-state-probe.swift`。A2 的部分测试样本未填写清单 ID。本轮复测见下。
- V1–V7 需要确认独立 Google 测试账号和任务样本。此次未向 Google Tasks 写入数据。

### 跨清单任务身份修复

- 根据用户在续作确认请求后的「继续」，更新 A2 的测试样本以填写真实清单 ID，并新增独立完成状态的回归用例。冻结验证清单和原有断言保留。修订后的测试文件供人审②复核，候选摘要见下。
- 修复前使用 `swift test --scratch-path /private/tmp/taskping-resume-swiftpm --filter TaskMutationStateTests/testSameTaskIDInDifferentListsHasIndependentCompletionState` 得到退出码 1。第二个清单的完成请求被拦下，撤销状态串到该清单，且该任务未处于进行中。
- 状态模型和菜单列表统一使用清单 ID 与任务 ID 组成的键，移除仅按任务 ID 匹配的后备路径。
- 修复后 `swift test --scratch-path /private/tmp/taskping-resume-swiftpm` 退出码 0，11 项通过。上节同一 Xcode 测试命令改用结果路径 `/private/tmp/taskping-cross-list-tests.xcresult` 后退出码 0，报告确认 11 项通过。OpenSpec 严格校验和 `git diff --check` 退出码 0。
- 未验证范围为 V1–V7，仍需确认独立 Google 测试账号。独立审查与人审③待进行。

### 今日任务加载

- 展开原构建的菜单后确认可访问界面。已有 Google 会话，菜单未自动加载。手动加载期间同时显示正在加载和空清单。
- 让菜单首次展开时自动恢复会话，在应用级保留任务状态。等待响应时显示加载状态。Tasks API 返回 401 后强制刷新令牌，再试一次。
- 第一轮自动加载实际发起请求，菜单最终提示刷新失败。系统日志包含 Tasks 请求的 200 和 304 响应。读取请求现绕过本地缓存，避免依赖旧响应。
- 最终候选的 SwiftPM 与 Xcode 测试均退出 0，各通过 11 项。Xcode 证据为 `/private/tmp/taskping-taskload-tests.xcresult`。阶段 1 与 2 的 OpenSpec 严格校验均通过。
- 最终构建已启动。等待打开菜单观察最终自动加载结果。未执行 Google Tasks 写入。

### 登录页重新打开

- 出现 `EINVAL` 的运行进程位于旧的 `/private/tmp/TaskPingDerived`。已从当前源码重建该路径，实际进程成功在 `127.0.0.1` 的动态端口监听授权回调。
- 第一次启动授权后，加载状态拦下了重复点击。等待浏览器回调时现在显示 `Reopen Google sign-in`，打开同一个待完成授权，复用已有回调监听和 PKCE 状态。授权返回后会清除重开入口。
- SwiftPM 与 Xcode 测试均退出 0，各通过 11 项。Xcode 证据为 `/private/tmp/taskping-reopen-tests.xcresult`。阶段 1、2 的 OpenSpec 严格校验与 `git diff --check` 均退出 0。
- 最新构建已启动，等待真实浏览器重开及授权结果。

### 刷新解码和任务勾选框

- 实际刷新返回 HTTP 200，菜单却报告数据缺失。回归样本先因缺少标题失败，再因缺少应用内部的 `listID` 失败。修复后清单解码只要求 API 的清单 ID，任务标题可省略，任务的清单 ID 由所属清单补齐。
- 修复版使用现有账号读完 7 个清单，筛出 2 条今天到期的未完成任务。统计为 Debug 匿名日志，未记录标题或凭据。
- 用户要求使用原生勾选框。今日任务勾选完成，Completed 中的已勾选任务取消勾选撤销。处理期间禁用该行，失败时可以再次切换重试。
- 当前构建的 SwiftPM 与 Xcode 测试各通过 12 项，OpenSpec 阶段 1 和阶段 2 严格校验均通过。Xcode 报告为 `/private/tmp/taskping-checkbox-tests.xcresult`。
- 本地实际菜单读取到两个原生复选框，并观察到 `Task completed`。代理未触发写回，独立测试账号的 V1–V7 尚未系统执行。

### 提交前整理

- 移除临时刷新统计。勾选失败后再次切换，复用完成和撤销的同一入口。
- `swift test --scratch-path /private/tmp/taskping-resume-swiftpm` 退出码 0，12 项通过。Xcode 默认 Debug 测试退出码 0，12 项通过，报告在 `/private/tmp/taskping-delivery-tests.xcresult`。
- `openspec validate --all --strict --no-interactive` 验证 2 个 change，退出码 0。`git diff --check` 退出码 0。

### 候选文件 SHA-256

- `TaskPing/TaskPingApp.swift` `7d3bde81120e6f5ede0e2f4a234f006f9d81d8d751cf77f8c25ecc9021a73d41`
- `Package.swift` `93bfe761f83dfe6e2cb2bf9c8f58ec47ae0c9703b5f8fd2fa639d1575d5ef40e`
- `TaskPing.xcodeproj/project.pbxproj` `81247733a01486ba1c929e99bd788b861ab827b60c6f06f93897ed72c801475c`
- `TaskPing/ContentView.swift` `d92da67eafac65ce6fb0e3f7e51e222bbe412283c3cd1882028b44deca4112cd`
- `TaskPing/GoogleOAuth.swift` `bfa8d48fec2ee1bfafb3a77afdcae080fe4479ba3cd3cd4e76aef84e9e97c314`
- `TaskPing/GoogleTasks.swift` `ef54bccf6f993ce4b4c3361c1db0d6dc671077d5d4d7de79dad21c6eaaff6235`
- `Tests/TaskPingTests/TaskPingTests.swift` `ea1c8022eb67e791368dcc4e3f8cab43f103cad0b61e2e32b2c81ed392484659`
- `openspec/config.yaml` `85b53dd24fbe7d19c8b0f0ddccf5e82600c5c372c76b57a2a89dc34dfb0fc5b9`

## Gate 1: Specification Review

- Decision: Approved. User message “确认通过” on 2026-12-11 after the capability, four requirements, scope, and non-goals were presented in chat.
- Reviewer identity: User; name not provided. Scope was the four planning artifacts listed below.
- Reviewed candidate digests:
  - `proposal.md`: `48779c7b392d30eaece86ab7a2d37a624ea1de20c43f0d0cb8ee31c1b75b9afc`
  - `design.md`: `67f31b60779616d9b5123c40d617402867c2b15d29a02934568dda2cce7dbf31`
  - `tasks.md`: `24e62a1c163b7b4b27531eedc3e5a5b3c98b59a175c6f4a5e679192628c84afe`
  - `specs/task-completion/spec.md`: `686d99ca3930bb1550345d3a3ebd380258b6b1099ca681fee41f1d9dec2ae96e`
- Limit: approval evidence is a chat confirmation, not an external approval system. Any change to these files invalidates this version binding.
- Post-approval update: the user asked to add automated tests during Gate ② preparation. `proposal.md` and the spec delta are unchanged, so the approved behavior contract is unchanged; `design.md` and `tasks.md` were re-bound to the digests above to add a pure mutation-state model, an injectable PATCH request builder, a `TaskPingTests` target, and tasks A1–A3.
- Gate ① does not authorize implementation: Gate ② must freeze the verification checklist first.

## Gate 2: Test Review

- Decision: Approved and frozen. User message “批准冻结（推荐）” on 2026-12-11 after the seven manual scenarios and automated tests A1–A4 were presented.
- Reviewer identity: User; name not provided.
- Frozen candidate digest: `verification-checklist.md` `918df6d4cd63173dfa44555590f2ce49c1ec91fb19fa8cee66748d2acfd8abfb`. Changes to this file require Gate ② re-approval.
- Scope: seven observable menu scenarios plus automated A1–A4 covering the PATCH request, the pure mutation state, and the 401 refresh-once retry. The menu panel itself remains manually verified because it cannot be driven reliably by the available automation.
- Red rule: tests are written before production code. A valid Red means the only failure is the missing production API or behavior. Syntax errors, missing test target, and dependency failures do not count.
- Formal verification evaluation: completion/undo state is serialized under `@MainActor` with an in-flight key set and an in-memory undo map. No persistent state machine or unsafe concurrency is introduced, so a model is not required; manual scenario verification plus later independent review are the substitute. Any shift to persisted pending actions reopens this decision.

## Gate 3: Final Review

- Status: Pending. Completion and undo mutate persistent Google Tasks data; release requires a reviewer who did not implement the change plus independent verification evidence.
