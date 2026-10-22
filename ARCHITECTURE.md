# ARCHITECTURE —— 桌面牧场 DesktopRanch 工程架构

> 文档分工：**玩法与数值以 [GDD.md](GDD.md) 为准**；**工程结构、分层边界、数据流、存档格式以本文为准**；[README.md](README.md) 只做项目概览与构建入口；[AGENTS.md](AGENTS.md) 是给 AI 协作者的执行规则。
>
> 状态标记：🔒 = 用户已确认的硬约束，不可变更；✅ = 已落地；📐 = 架构方案（实施对应里程碑时按此执行，偏离需先改本文）。

## 一、硬约束 🔒

| 项 | 约束 |
|---|---|
| 定位 | 仿《动物栏：桌面牧场》的 macOS 桌面放置游戏；自用与朋友分享，不发布、不商用 |
| 技术栈 | 纯 AppKit + SpriteKit，禁止 SwiftUI |
| 系统 | 部署目标 macOS 12.0，不得使用更高版本 API |
| 依赖 | 零第三方依赖（不用任何 SPM/CocoaPods/Carthage 包），只用系统框架 |
| 签名 | ad-hoc（`CODE_SIGN_IDENTITY = "-"`），无开发团队、不公证 |

派生约束（由硬约束推出）：
- macOS 12 可用：Combine、`async/await`（运行时可用但本项目不用，见 A2）、`NSScreen.safeAreaInsets`（刘海）。不可用：Observation（14+）、SwiftData（14+）、`MenuBarExtra`（13+）、`SMAppService`（13+，开机自启需走旧 API，见 M4）。
- ad-hoc 签名 → 朋友首次打开需右键打开或去 quarantine；不能用需要证书的能力（iCloud、推送、App Groups）。
- 未启用 App Sandbox → 存档路径为真实的 `~/Library/Application Support/DesktopRanch/`。

## 二、架构决策记录（ADR）

| # | 决策 | 理由 | 状态 |
|---|---|---|---|
| A1 | **GameCore 拆成独立 framework target**（只链接 Foundation），App target 依赖它；另建无宿主的 `GameCoreTests` 单测 target | 编译期强制"逻辑不依赖渲染"：GameCore 根本看不到 Render 类型；单测不需要启动带透明窗口的 App；保留移植 Godot 的后路 | 📐 M0.5 |
| A2 | **单线程模型**：GameCore、渲染、存档序列化全部在主线程；仅存档文件写入可丢到后台串行队列 | 数据量极小（12 只动物），多线程只会带来竞态；Swift 5 mode 不开 strict concurrency | 📐 |
| A3 | **单向数据流**：输入 → `GameCommand` → `GameEngine.apply` → 状态变更 + `[GameEvent]` → 表现层消费 | 规则只有一个入口，可单测、可回放；表现层不能直接改状态 | 📐 M1 |
| A4 | **逻辑时钟与渲染解耦**：逻辑由主 RunLoop 上 1s `Timer`（`.common` mode）驱动；SKView 只负责动画，隐藏/遮挡时 `isPaused = true` | 隐藏牧场时游戏照常运行但不耗渲染 CPU；菜单打开时 tick 不停 | 📐 M0.5 |
| A5 | **纯表现状态不进 GameCore、不存档**：动物 x 坐标、朝向、走动目标、跟随状态只存在于 Render | GameCore 只关心规则；读档后动物随机落位即可，无玩法损失 | 📐 M1 |
| A6 | **时间可注入**：GameCore 不调用 `Date()`，由调用方传入 `now`；两次 tick 间隔 > 60s（休眠/卡死）按离线规则结算；时间倒退按 0 处理 | 离线结算与在线 tick 走同一套可测逻辑；防止系统休眠造成"在线产便便"的不公平 | 📐 M1 |
| A7 | **商店/详情等复杂 UI 用 AppKit 独立浮动面板**（非激活 NSPanel，锚定在牧场条上方）；牧场条内只放轻量 HUD（金币数、商店按钮） | 120pt 条状窗口塞不下表单类 UI；AppKit 控件文本渲染、滚动、布局远强于 SKLabel 手搓 | 📐 M1 |
| A8 | **存档 = 单个 JSON + 版本号 + 原子写 + 一份备份**；迁移函数为纯函数放 GameCore | 零依赖、可人工查看修档、可单测迁移 | 📐 M1 |
| A9 | **素材用 `Assets.xcassets` 内的 `.spriteatlas`**，按动物分 atlas，nearest 过滤 | 编译期打包成纹理图集，SpriteKit 原生加载，减少 draw call | 📐 M2 |
| A10 | **数值类型**：金币 `Int`（64 位）；产出按 `Double` 累积器计算，落地时取整，余数留存 | 倍率（1.3/1.7/抚摸 +10%）必然产生小数，累积器避免长期取整损失 | 📐 M1 |
| A11 | **随机数可注入**：GameCore 只用 `RandomSource` 协议，生产用系统随机，测试用固定种子 | 繁育概率、便便间隔可确定性测试 | 📐 M1 |
| A12 | **配置与代码分离**：`Data/*.json` 由 App 读取为 `Data` 后交给 GameCore 解码 + 校验；校验失败启动即崩并报出具体字段（仅 Debug），Release 回退到内置默认值并记录日志 | GameCore 不碰 Bundle；配置写错第一时间暴露 | 📐 M1 |
| A13 | **屏幕适配分阶段**：M1 仅主屏底部 + 监听屏幕参数变化重排；多屏选择、贴任意边缘放 M3 | 控制范围；但重排在 M0.5 就要做，否则外接显示器即错位 | 📐 M0.5 / M3 |

## 三、分层与依赖方向

```
┌──────────────────────────────────────────────────────────────┐
│ App target (DesktopRanch.app)                                │
│                                                              │
│  App/  组合根 ──┬──> GameSession ──> GameCore.framework       │
│                 │        │  ▲                                │
│                 │ events │  │ commands                       │
│                 │        ▼  │                                │
│                 ├──> Render/ (SpriteKit：场景、节点、手势)    │
│                 ├──> UI/     (AppKit：商店、详情面板)          │
│                 ├──> Window/ (NSPanel、屏幕布局、菜单栏)       │
│                 └──> Persistence/ (存档文件 IO)               │
└──────────────────────────────────────────────────────────────┘
GameCore.framework：只 import Foundation，不知道上面任何一层的存在
```

依赖规则（违反即为架构缺陷）：
1. **GameCore** 不 import AppKit/SpriteKit/SwiftUI/Combine，不访问 Bundle、FileManager、`Date()`、全局随机数。
2. **Render / UI** 只读 GameCore 的状态快照与事件，写操作一律通过 `GameSession.send(_:)` 发命令。
3. **Render 与 UI 互不引用**，需要联动（如右键动物打开详情面板）时经由 GameSession 的回调路由。
4. **Window** 只管窗口几何与系统交互，不懂游戏规则。
5. **App/** 是唯一知道所有层的地方（组合根），负责创建与连线，不写规则也不写表现。

## 四、目录结构（目标态）

```
DesktopRanch/                         # 仓库根
├── DesktopRanch.xcodeproj
├── ARCHITECTURE.md / GDD.md / README.md / AGENTS.md / ASSETS_CREDITS.md
├── DesktopRanch/                     # App target（同步文件夹）
│   ├── main.swift                    ✅
│   ├── App/
│   │   ├── AppDelegate.swift         ✅ 生命周期、组合根
│   │   ├── GameSession.swift         📐 持有 GameEngine，驱动 tick，分发命令与事件，触发存档
│   │   └── SystemEventsObserver.swift📐 休眠/唤醒、锁屏、屏幕参数变化、即将退出
│   ├── Window/
│   │   ├── RanchPanel.swift          ✅ 透明置顶非激活面板
│   │   ├── PanelController.swift     ✅ 条状区域布局、显示/隐藏（M0.5 加重排与暂停）
│   │   ├── ScreenLayout.swift        📐 计算目标屏幕与条带 frame（纯函数，便于以后支持多屏/边缘）
│   │   └── StatusItemController.swift✅ 菜单栏
│   ├── Render/
│   │   ├── RanchSKView.swift         ✅ 点击穿透 hitTest
│   │   ├── RanchScene.swift          ✅ 场景与分层容器
│   │   ├── WorldPresenter.swift      📐 状态快照/事件 → 节点增删改（按实体 id 对账）
│   │   ├── Nodes/                    📐 AnimalNode ✅（待迁入）、CoinNode、PoopNode、HUDNode、FacilityNode
│   │   ├── Input/                    📐 GestureRecognizer（点击/长按拖拽/右键/中键）、FollowController
│   │   ├── SpriteCatalog.swift       📐 纹理名解析、品质变体回退、atlas 预加载
│   │   └── PixelScale.swift          ✅ 整数倍缩放与像素吸附
│   ├── UI/                           📐 AppKit 浮动面板
│   │   ├── FloatingPanelController.swift   通用：锚定牧场条上方、Esc/点外部关闭
│   │   ├── ShopViewController.swift
│   │   └── DetailViewController.swift
│   ├── Persistence/
│   │   └── SaveStore.swift           📐 读写文件、原子写、备份轮换
│   └── Resources/
│       ├── Data/                     📐 animals.json / qualities.json / slots.json / items.json / facilities.json
│       └── Assets.xcassets/          📐 AppIcon、<animal>.spriteatlas、ui.spriteatlas
├── GameCore/                         📐 framework target（同步文件夹）
│   ├── Model/                        GameState、AnimalState、GroundItem（金币/便便）、Quality、ID 类型
│   ├── Config/                       GameConfig 与各 Spec、ConfigValidator
│   ├── Engine/                       GameEngine、GameCommand、GameEvent、GameError
│   ├── Systems/                      Growth、Production、Care、Slot、Breeding、Facility（纯函数/值类型）
│   ├── Simulation/                   OfflineSimulator
│   ├── Persistence/                  SaveCodec（编解码 + schemaVersion 迁移，纯函数）
│   └── Support/                      RandomSource、SeededRandom
└── GameCoreTests/                    📐 单测 target（无宿主 App）
```

说明：`Resources/` 下的文件经同步文件夹自动进入 Copy Bundle Resources，且**默认平铺进 bundle 根目录**，因此资源文件名必须全局唯一（JSON 文件名本身已唯一，素材统一走 xcassets 规避此问题）。

## 五、核心数据流

### 5.1 一次交互（以"点击动物抚摸"为例）

```
mouseDown（RanchScene）
  → GestureRecognizer 判定为 tap，命中 AnimalNode(id)
  → session.send(.pet(animalID))
  → GameEngine.apply(.pet, now)  —— 校验 → 改 GameState → 返回 [.animalPetted(id, until)]
  → GameSession 标记 dirty，把事件广播给 WorldPresenter / 已打开的 UI 面板
  → WorldPresenter：AnimalNode 播放爱心动画；DetailPanel（若打开）刷新数值
```

命令失败（金币不足、栏位已满等）返回 `GameError`，由发起方决定表现（HUD 抖动/面板提示），GameCore 不关心怎么提示。

### 5.2 逻辑 tick

```
Timer(1s) → session.tick(now: Date())
  gap = now - state.lastTickAt
  gap < 0            → 视为 0（系统时间被回拨）
  gap ≤ 60s          → engine.tick(dt: gap)      在线：成长/产币/便便/健康/设施
  gap > 60s          → OfflineSimulator.settle   离线规则：50% 效率、上限 8h、不产便便（GDD D3）
  → [GameEvent] 广播；state.lastTickAt = now
```

启动读档时同样走 `gap > 60s` 分支完成离线结算，并产生一个 `.offlineSettled(summary)` 事件供 UI 弹"欢迎回来"。

### 5.3 GameCore 对外接口（草案）

```swift
public final class GameEngine {
    public init(config: GameConfig, state: GameState, random: RandomSource)
    public private(set) var state: GameState
    public func apply(_ command: GameCommand, now: Date) -> Result<[GameEvent], GameError>
    public func tick(now: Date) -> [GameEvent]
}

public enum GameCommand {
    case buyAnimal(speciesID: String, quality: Quality)
    case release(AnimalID)
    case buySlot
    case pet(AnimalID)
    case feed(AnimalID, itemID: String)
    case collect(GroundItemID)        // 金币拾取 / 便便清理
    case useMedicine(AnimalID)
    case dragStep(AnimalID)           // 拖拽期间按节流频率发送，触发掉币（GDD 1.3）
    case startBreeding(AnimalID, AnimalID)
    case upgradeFacility(facilityID: String)
}

public enum GameEvent {
    case walletChanged(Int)
    case animalAdded(AnimalID), animalRemoved(AnimalID), animalGrewUp(AnimalID)
    case animalStatusChanged(AnimalID)          // 心情/健康/生病/抚摸加成变化
    case groundItemSpawned(GroundItemID, owner: AnimalID?), groundItemRemoved(GroundItemID)
    case breedingFinished(child: AnimalID)
    case offlineSettled(OfflineSummary)
}
```

表现层的同步策略：**启动/读档时按快照全量建节点，之后只吃增量事件**；WorldPresenter 以实体 id 维护 `[ID: SKNode]` 字典，事件里只带 id，具体数据回查 `engine.state`，避免事件携带过期数据。

### 5.4 实体归属

| 实体 | 归属 | 是否存档 |
|---|---|---|
| 金币余额、动物（品种/品质/成长/心情/健康/加成截止时间）、栏位数、设施等级与统计、繁育进度 | GameCore | 是 |
| 地面金币、便便（id、所属动物、生成时间） | GameCore | 是 |
| 动物 x 坐标、朝向、行走目标、拖拽/跟随状态、动画帧 | Render | 否 |
| 窗口位置/显示状态、面板开关 | Window / UI | M4 起存 `UserDefaults` |

地面物品与动物位置的衔接：GameCore 只说"动物 A 掉了一枚金币 #42"，落点由 Render 取动物当前位置决定。

## 六、存档

- 路径：`~/Library/Application Support/DesktopRanch/save.json`，上一份成功存档保留为 `save.bak.json`。
- 格式：`{ "schemaVersion": 1, "savedAt": "...", "state": { ... } }`，日期用 ISO8601。
- 写入：`JSONEncoder` 在主线程编码出 `Data` → 后台串行队列 `write(to:options: .atomic)`；成功后再轮换备份。
- 触发：状态 dirty 时每 30s 一次；`applicationWillTerminate`、系统即将休眠、牧场隐藏时立即一次。
- 读取：主存档解码失败 → 尝试备份 → 仍失败则把坏文件改名为 `save.corrupt-<时间戳>.json` 保留现场，再开新档并在菜单栏提示。**永不静默覆盖坏档。**
- 迁移：`SaveCodec` 按 `schemaVersion` 逐级执行 `migrate_v1_to_v2` 等纯函数；每次改 `GameState` 结构必须同时加迁移和对应单测。

## 七、渲染与输入

- **场景分层**（zPosition）：地面 -10、装饰/设施 0、便便 5、动物 10、金币 15、特效 20、HUD 100。
- **点击穿透**：`RanchSKView.hitTest` → `RanchScene.interactiveNode(at:)`；可交互节点通过协议或 `name ∈ {"animal","ui","pickup"}` 判定，**不允许按实例引用判定**（当前 M0 的 `=== animal` 写法在 M0.5 改掉）。新增可点元素必须进入这套判定。
- **手势**（GDD D5）：
  - 左键：按下后 0.25s 内且位移 < 4pt 抬起 = tap；否则进入拖拽，拖拽期间每 0.5s 发一次 `.dragStep`。
  - 右键 `rightMouseDown`：打开详情面板。
  - 中键 `otherMouseDown`（buttonNumber == 2）：切换跟随。跟随期间在 `update` 中读 `NSEvent.mouseLocation`（无需辅助功能权限），x 方向限制在牧场条内。
  - 拖拽一旦在本窗口按下，后续 drag 事件即使移出命中区域也会继续送达，无需全局监听。
- **像素规范**：素材 1px = `PixelScale.unit`（3pt）；节点最终位置四舍五入到整 pt；所有纹理 `.nearest`。
- **性能策略**（红线：常驻 CPU < 1%，内存 < 100MB）：
  1. 牧场隐藏、窗口被完全遮挡（`occlusionState`）、锁屏、休眠 → `skView.isPaused = true`。
  2. 空闲降帧：无交互超过 10s 降到 15fps，有鼠标事件恢复 30fps。
  3. 走动用 `SKAction` 驱动而非每帧手算；`update` 中只保留跟随等必须逐帧的逻辑。
  4. 同屏 sprite 预算约 60 个（GDD 第五节），地面物品需设上限（数值待 GDD 补充，见第十节）。
  5. 每个里程碑验收都要用 `ps`/活动监视器实测并把数据写进 README。

## 八、窗口与系统集成

- `RanchPanel`：`.borderless + .nonactivatingPanel`、`.statusBar` 层级、`canJoinAllSpaces + fullScreenAuxiliary + stationary`。✅
- 屏幕：M0.5 起监听 `NSApplication.didChangeScreenParametersNotification` 重算 frame，场景 `didChangeSize` 中重排地面与动物活动范围；刘海屏不受影响（牧场在底部）。Dock 自动隐藏时 `visibleFrame` 会变化，同样走重排。
- 浮动面板（商店/详情）：同为非激活 NSPanel，层级与牧场一致，出现在牧场条上方；关闭方式为关闭按钮、Esc、点击面板外（本地事件监听）。因不激活 App，**面板内不放需要键盘输入的控件**；如未来必须输入（如给动物起名）再评估临时激活。
- 开机自启（M4）：macOS 12 无 `SMAppService`，用 `SMLoginItemSetEnabled` + 内嵌 helper 成本过高，**优先方案是在设置里引导用户手动加入"登录项"**，自用场景足够。

## 九、测试与验证

| 层 | 方式 | 要求 |
|---|---|---|
| GameCore | `GameCoreTests` 单测（XCTest，无宿主） | 每个 System、离线结算、存档迁移、配置校验都有单测；用固定种子与注入时间 |
| 配置 | 单测里加载真实 `Data/*.json` 跑 ConfigValidator | 防止改 JSON 改坏 |
| Render/UI | 人工验证 | 本机无屏幕录制/辅助功能权限，**需用户肉眼确认**，不得声称已截图验证 |
| 性能 | `ps -o %cpu,rss -p <pid>` 采样 | 每个里程碑记录空闲/交互两种状态 |

命令：
```bash
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Debug build
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch test   # M0.5 加入测试 target 后可用
```

## 十、里程碑（工程视角，玩法需求见 GDD 第四节）

| 里程碑 | 工程内容 | 验收 |
|---|---|---|
| M0 技术验证 ✅ | 透明置顶条 + 占位精灵 + 点击穿透 + 菜单栏 | 已完成 |
| **M0.5 工程基建** 📐 | 初始化 git；新增 GameCore framework 与 GameCoreTests target 并加入共享 scheme；穿透判定改为按名称/协议；隐藏/遮挡时暂停渲染；屏幕参数变化重排 | `build` 与 `test` 均通过；隐藏牧场后 CPU ≈ 0；插拔显示器/切换 Dock 后条带位置正确 |
| M1 核心循环 | GameCore 模型/引擎/成长/产币/栏位/离线结算/存档；Data JSON（兔子、小猫、狐狸）；WorldPresenter、CoinNode、HUD；商店与详情面板 | GDD M1 验收 + GameCore 单测覆盖上述系统 + 重启不丢档 |
| M2 互动与负反馈 | 手势全套、便便/健康/药品/喂食；SpriteCatalog + 正式素材 | GDD M2 验收 |
| M3 扩展 | 繁育、设施、装饰；ScreenLayout 支持多屏与贴边/长度调节 | GDD M3 验收 |
| M4 打磨与打包 | 音效、设置面板（UserDefaults）、登录项引导、Universal Release 打包脚本 | 在一台 Intel/macOS 12 机器上实测可运行 |

## 十一、待定问题（实施前需确认或补进 GDD）

1. 地面金币/便便的同屏上限与溢出规则（如超过 N 枚自动合并或自动入账），属于数值设计，应先补进 GDD。
2. 拖拽掉币的频率与每次金额，GDD 目前只描述了现象，未给数值。
3. 抚摸"提升心情"中心情值的范围与作用，GDD 3.2 只定义了抚摸的产币加成。
4. M1 的商店入口：HUD 按钮与菜单栏入口是否都要。

## 十二、风险

| 风险 | 影响 | 缓解 |
|---|---|---|
| 手写 `project.pbxproj` 新增 framework/test target 易出错 | 工程打不开或构建失败 | M0.5 单独一步完成，改前备份 pbxproj，改后立即 build + test；备选方案：GameCore 暂留 App target 内、测试改用宿主测试（边界退化为约定约束） |
| SpriteKit 常驻 CPU 难以压到 1% | 违反性能红线 | 第七节的暂停/降帧策略；若仍不达标，评估空闲时完全停止渲染、仅在有动画时恢复 |
| 非激活面板的键盘与焦点行为 | 面板无法输入、Esc 不生效 | 面板内不放输入控件；Esc 用本地事件监听 |
| 未纳入版本控制 | 改坏无法回退 | M0.5 第一步 `git init` |
| 朋友机器系统版本/架构多样 | 无法运行 | Universal 构建 + 在 macOS 12 Intel 实机验证 |
