# TaskPing

macOS 菜单栏常驻的 Google Tasks 提醒工具。原生 Swift、SwiftUI、AppKit，无第三方 SDK。

## 本地运行

1. 环境：macOS 14+、Xcode（Swift 6）。
2. 准备 Google OAuth **桌面应用**客户端（启用 Google Tasks API，配置同意屏幕）。把客户端 ID 填到 `TaskPing/GoogleOAuthClientID.txt` 和 `TaskPing/Resources/Info.plist` 的 `GoogleOAuthClientID`。
3. 把 `TaskPing/GoogleOAuthClientSecret.example.txt` 复制为 `TaskPing/GoogleOAuthClientSecret.txt`，填入该客户端 JSON 里的 `installed.client_secret`。Xcode 和 SwiftPM 构建都从这个资源文件读取。
4. 用 Xcode 打开 `TaskPing.xcodeproj` 运行 `TaskPing` target，或执行 `swift build`。
5. 点击菜单栏的清单图标，选择 Sign in with Google，在浏览器中完成授权。

`TaskPing/GoogleOAuthClientSecret.txt` 含凭据，已加入 `.gitignore`，不要提交到公开仓库。桌面客户端的 secret 不是真正的机密，但仍应按自己的凭据管理规则处理。

## 回调机制

登录时应用在 `127.0.0.1` 的随机端口监听 `/oauth/callback`，用 state + PKCE 校验浏览器回调，再用授权码换取令牌。refresh token 存在 Keychain 的 `com.taskping.google / refresh-token`。
