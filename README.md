# TaskPing

macOS 菜单栏常驻的 Google Tasks 提醒工具。原生 Swift、SwiftUI、AppKit，无第三方 SDK。

## 功能

- 查看今天到期和逾期未完成的任务。菜单默认预览 5 条，展开后可滚动查看。
- 点击任务旁的 ⓘ 查看完整标题和备注。勾选任务可同步完成状态，也可在本次会话中撤销。
- 登录后约每分钟同步一次 Google Tasks，也可点击刷新按钮立即同步。
- 在设置中选择声音、弹窗或两者，试听提醒，配置开机登录和展开列表的行数。
- 界面支持简体中文和英文，可选择跟随系统、浅色、午夜蓝、森林绿或暖琥珀主题。

## 界面

以下截图使用示例任务，展示简体中文的菜单栏列表和任务详情。

<p>
  <img src="docs/screenshots/task-list.png" width="320" alt="TaskPing 中文任务列表，显示今日待办和逾期未完成任务">
  <img src="docs/screenshots/task-details.png" width="320" alt="TaskPing 中文任务详情，显示完整标题和可滚动的多行备注">
</p>

## 切换语言和主题

点击菜单栏里的齿轮，进入 **Appearance → Language** 并选择 **简体中文**。要切回英文，在 **外观 → 语言** 里选择 **English**。界面和日期格式会立即更新，Google Tasks 的任务标题和备注保留原文。

主题也在外观设置中。语言和主题会在重启后自动恢复。

## 设置提醒时间

Google Tasks 的公开 API 只提供计划日期。要指定当天的提醒时间，在任务标题或备注中加入 24 小时制的 `HH:mm`，例如 `09:30 Review project notes`。标题中的有效时间优先。没有时间标记的当天任务使用本机时间 09:00 和 20:00。

## 本地运行

1. 环境：macOS 14+、Xcode（Swift 6）。
2. 准备 Google OAuth **桌面应用**客户端（启用 Google Tasks API，配置同意屏幕）。把客户端 ID 填到 `TaskPing/GoogleOAuthClientID.txt` 和 `TaskPing/Resources/Info.plist` 的 `GoogleOAuthClientID`。
3. 把 `TaskPing/GoogleOAuthClientSecret.example.txt` 复制为 `TaskPing/GoogleOAuthClientSecret.txt`，填入该客户端 JSON 里的 `installed.client_secret`。Xcode 和 SwiftPM 构建都从这个资源文件读取。
4. 用 Xcode 打开 `TaskPing.xcodeproj` 运行 `TaskPing` target，或执行 `swift build`。
5. 点击菜单栏的清单图标，选择 **Sign in with Google** 或 **使用 Google 登录**，在浏览器中完成授权。

`TaskPing/GoogleOAuthClientSecret.txt` 含凭据，已加入 `.gitignore`，不要提交到公开仓库。桌面客户端的 secret 不是真正的机密，但仍应按自己的凭据管理规则处理。

## 回调机制

登录时应用在 `127.0.0.1` 的随机端口监听 `/oauth/callback`，用 state + PKCE 校验浏览器回调，再用授权码换取令牌。refresh token 存在 Keychain 的 `com.taskping.google / refresh-token`。
