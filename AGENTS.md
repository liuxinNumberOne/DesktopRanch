# AGENTS.md

DesktopRanch —— 一款 macOS 桌面放置游戏。开源分享，不以商业化为目的。

## 文档权威（开工前按需阅读）

| 要做的事 | 先读 |
|---|---|
| 实现或调整玩法规则 | `GDD.md` |
| 调整数值 | `DesktopRanch/Resources/Data/balance.json5` |
| 新增文件、跨层调用、改数据流/存档/窗口行为 | `ARCHITECTURE.md` |
| 引入素材 | `ASSETS_CREDITS.md` |

- **数值唯一来源是 `DesktopRanch/Resources/Data/balance.json5`**（用户会直接手改）。调数值只改它，不需要同步 GDD；GDD 第三节是设计初值。禁止在代码里硬编码任何游戏数值。所有数值为我方原创，禁止从任何第三方游戏解包/提取数据或素材。
- 改 `balance.json5` 结构（增删改字段）时：新字段必须带中文注释与单位、使用人类直觉单位（分钟/小时/百分比），同步更新解码层、ConfigValidator、ARCHITECTURE 11.2 分段表，并提升 `version`。
- 架构偏离：先改 `ARCHITECTURE.md`（并经用户同意），再写代码。GDD 未覆盖的规则不得在代码里自行拍板，先补进 GDD（3.10 节"其他规则"）。
- 数据结构与 JSON 字段以 ARCHITECTURE 第十一节为准；实施顺序按第十二节逐步提交。
- 改数值后跑 `EconomySimulationTests`，把未达成的 `targets` 与实际时间报告给用户，由用户决定调数还是调目标。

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
| `DesktopRanch/Resources/` | `Data/balance.json5` 全部数值、`Assets.xcassets` 素材 |
| `GameCore/` | 纯逻辑 framework：模型、配置、引擎、各 System、离线结算、存档编解码与迁移 |
| `GameCoreTests/` | GameCore 单测 |

## 开发约定

- 当前进度：M2 已合入 `main` 并打 `v1.0.0`；M3 功能完成（繁育按 D12 移除），栏位上限 30（旧档超编动物载入时自动放归 50% 返还），性能已复测（空闲 5fps 约 3%，未达 1% 红线，按用户决定不暂停渲染）；待实机验收后勾选 M3 并合入 `main`。
- 交互约定（GDD D5、D8、D9）：左键点击动物=收取钱袋+抚摸、左键点便便=清理、鼠标划过地面金币=拾取、左键长按拖拽=移动动物（从钱袋掉币）、右键动物=打开牧场面板并选中、中键=切换跟随；投喂/用药模式下左键撒食/用药、右键退出。手势识别在 `Render/Input`，识别结果转为 `GameCommand`。
- 界面结构（GDD D10、ARCHITECTURE 7.1）：右侧小屋（金币牌、快捷食物、展开菜单）、左侧路灯（收起牧场）；动物活动区不含这两块。
- 点击穿透：靠 `PanelController` 动态切换 `ignoresMouseEvents`，不靠透明像素也不靠 `hitTest`（Metal 渲染下两者都无效）。可交互节点按名称/协议判定（`animal`/`ui`/`pickup`），入口是 `RanchScene.interactiveNode(at:)`；新增可点元素必须走这套判定，禁止按实例引用判定。
- 复杂 UI 用 AppKit 浮动面板，不要在 120pt 牧场条里用 SKLabel 手搓表单；面板为非激活窗口，不放键盘输入控件。
- 新增动物/物品/设施：改 `balance.json5` + 放素材，不改逻辑代码；若必须改代码，说明配置结构缺什么。
- 像素素材统一 `filteringMode = .nearest`，走 `PixelScale.unit` 整数倍缩放，节点坐标吸附整数 pt。
- 代码注释宁缺毋滥，只写非显而易见的"为什么"。UI 文案用中文。
- 素材入库必须在 `ASSETS_CREDITS.md` 登记；主体只用可自由嵌入分发的素材（CC0 或自有）；受限授权素材嵌入分发前先问用户。不得临摹/提取任何第三方游戏美术。

## 版本控制（详见 ARCHITECTURE 第十三节）

- 远端 `origin` 为 GitHub `liuxinNumberOne/DesktopRanch`。日常开发在 `dev`，一步一个提交；`main` 只放里程碑验收通过的版本，合并由用户决定，禁止直接往 `main` 提交。
- 提交信息中文 + 里程碑前缀，如 `[M1] 新增 GameEngine 产币逻辑`。
- **只在用户要求时提交或推送**；禁止 force push、改写已推送历史。

## 协作偏好

- 先只读检查、提出方案，用户明确批准后实施；批准范围内不重复确认。
- 最小 diff，禁止顺手重构；改动后须真实构建（与测试）验证，如实报告未验证项。
- 发现架构风险或破坏性改动时主动标注，并给出备选方案。
