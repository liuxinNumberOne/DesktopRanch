# AGENTS.md

DesktopRanch —— 仿《动物栏：桌面牧场》的 macOS 桌面放置游戏。自用/分享，不发布不商用。

## 文档权威（开工前按需阅读）

| 要做的事 | 先读 |
|---|---|
| 实现或调整玩法、数值 | `GDD.md` |
| 新增文件、跨层调用、改数据流/存档/窗口行为 | `ARCHITECTURE.md` |
| 引入素材 | `ASSETS_CREDITS.md` |

- 数值调整：先改 `GDD.md`，再同步 `Data/*.json`；两者不一致以 GDD 为准。GDD 数值为我方原创，禁止从原作解包/提取数据或素材。
- 架构偏离：先改 `ARCHITECTURE.md`（并经用户同意），再写代码。ARCHITECTURE 第十一节的待定问题未确认前不得自行拍板数值。

## 硬约束（用户已确认，不可变更）

- 纯 **AppKit + SpriteKit**，禁止 SwiftUI。
- 部署目标 **macOS 12.0**，不得使用更高版本 API（如 `MenuBarExtra`、Observation、SwiftData、`SMAppService`）。拿不准的 API 先查可用版本。
- **零第三方依赖**，只用系统框架。
- **ad-hoc 签名**（`CODE_SIGN_IDENTITY = "-"`），无开发团队，勿改签名配置。
- Swift 5 language mode，不开 strict concurrency。

## 架构红线（详见 ARCHITECTURE 第三节）

- **GameCore 只 import Foundation**，且不调用 `Date()`、全局随机数、Bundle、FileManager——时间、随机源、配置数据均由外部注入。
- 状态只能通过 `GameCommand → GameEngine.apply` 修改；Render/UI 只读状态、只发命令，不写规则。
- Render 与 UI 互不引用；组合与连线只在 `App/`。
- 动物坐标、朝向等纯表现状态留在 Render，不进 GameCore、不存档。
- 全部代码在主线程运行；只有存档文件写入可放后台串行队列。
- 改 `GameState` 结构 = 必须同时提升 `schemaVersion`、写迁移函数、写迁移单测。
- **性能红线**：常驻 CPU < 1%、内存 < 100MB、30fps 上限。新增每帧代码前评估开销；规则计算一律放 1s 逻辑 tick，不放 `update`。

## 工程文件注意

- `project.pbxproj` 为手写，使用 **PBXFileSystemSynchronizedRootGroup**（objectVersion 77）：同步目录下新增/删除文件**自动**进出 target，禁止手动往 pbxproj 加文件引用。
- 新增 target（如 M0.5 的 GameCore/GameCoreTests）属于 pbxproj 结构改动：改前备份，改后立即 build + test，并同步更新共享 scheme。
- 共享 scheme 位于 `xcshareddata/xcschemes/`，勿删。
- 同步目录下的资源会平铺进 bundle 根目录，资源文件名必须全局唯一；素材统一放 `Assets.xcassets` 的 `.spriteatlas`。

## 构建与验证

```bash
cd /Users/kaixin/Documents/Others/Games/DesktopRanch
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Debug build
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch test   # M0.5 起
```

- 运行：`open <DerivedData>/Build/Products/Debug/DesktopRanch.app`；无 Dock 图标，看屏幕底部，菜单栏叶子图标退出。
- 本机 `screencapture` 无屏幕录制权限、osascript 无辅助功能权限：**UI 效果需请用户肉眼确认，不得声称已截图验证**。
- CPU/内存：`ps -o %cpu,rss -p $(pgrep -f DesktopRanch.app)`，里程碑验收时把结果写进 README 性能记录表。
- GameCore 改动必须有对应单测（固定随机种子、注入时间）。

## 目录职责

| 目录 | 职责 |
|---|---|
| `DesktopRanch/App/` | 入口、组合根、GameSession（tick、命令分发、存档触发）、系统事件监听 |
| `DesktopRanch/Window/` | 透明置顶 NSPanel、屏幕布局、菜单栏 |
| `DesktopRanch/Render/` | SpriteKit 场景、节点、手势识别、状态→节点同步；只做表现 |
| `DesktopRanch/UI/` | AppKit 浮动面板（商店、详情、设置） |
| `DesktopRanch/Persistence/` | 存档文件 IO（原子写、备份轮换） |
| `DesktopRanch/Resources/` | `Data/*.json` 配置、`Assets.xcassets` 素材 |
| `GameCore/` | 纯逻辑 framework：模型、配置、引擎、各 System、离线结算、存档编解码与迁移 |
| `GameCoreTests/` | GameCore 单测 |

## 开发约定

- 当前进度：M0 完成；下一步 M0.5 工程基建（见 ARCHITECTURE 第十节）。里程碑完成后更新 README 勾选框与性能记录。
- 交互约定（GDD D5）：左键点击=抚摸/拾取、左键长按拖拽=移动动物（掉币）、右键=详情面板、中键=切换跟随。手势识别在 `Render/Input`，识别结果转为 `GameCommand`。
- 点击穿透：可交互节点按名称/协议判定（`animal`/`ui`/`pickup`），入口是 `RanchScene.interactiveNode(at:)`；新增可点元素必须走这套判定，禁止按实例引用判定。
- 复杂 UI 用 AppKit 浮动面板，不要在 120pt 牧场条里用 SKLabel 手搓表单；面板为非激活窗口，不放键盘输入控件。
- 新增动物/物品/设施：改 JSON + 放素材，不改逻辑代码；若必须改代码，说明 schema 缺什么。
- 像素素材统一 `filteringMode = .nearest`，走 `PixelScale.unit` 整数倍缩放，节点坐标吸附整数 pt。
- 代码注释宁缺毋滥，只写非显而易见的"为什么"。UI 文案用中文。
- 素材入库必须在 `ASSETS_CREDITS.md` 登记；主体只用 Kenney CC0；受限授权素材嵌入分发前先问用户。不得临摹/提取原作美术。

## 协作偏好

- 先只读检查、提出方案，用户明确批准后实施；批准范围内不重复确认。
- 最小 diff，禁止顺手重构；改动后须真实构建（与测试）验证，如实报告未验证项。
- 发现架构风险或破坏性改动时主动标注，并给出备选方案。
