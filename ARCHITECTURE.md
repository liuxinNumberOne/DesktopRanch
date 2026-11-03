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
| A7 | **商店/牧场/设置等复杂 UI 用 AppKit 独立浮动面板**（非激活 NSPanel，锚定在牧场条上方）；牧场条内只放轻量 HUD（右侧小屋、左侧路灯，见 7.1） | 120pt 条状窗口塞不下表单类 UI；AppKit 控件文本渲染、滚动、布局远强于 SKLabel 手搓 | 📐 M1 |
| A8 | **存档 = 单个 JSON + 版本号 + 原子写 + 一份备份**；迁移函数为纯函数放 GameCore | 零依赖、可人工查看修档、可单测迁移 | 📐 M1 |
| A9 | **素材用 `Assets.xcassets` 内的 `.spriteatlas`**，按动物分 atlas，nearest 过滤 | 编译期打包成纹理图集，SpriteKit 原生加载，减少 draw call | ✅ |
| A10 | **数值类型**：金币 `Int`（64 位）；产出按 `Double` 累积器计算，落地时取整，余数留存 | 倍率（1.3/1.7/抚摸 +10%）必然产生小数，累积器避免长期取整损失 | 📐 M1 |
| A11 | **随机数可注入**：GameCore 只用 `RandomSource` 协议，生产用系统随机，测试用固定种子 | 便便间隔等随机行为可确定性测试 | ✅ M1 |
| A12 | **全部数值集中在单个 `balance.json5`，它是数值的唯一来源**；App 读取为 `Data`（外部覆盖文件优先，见 11.2）后交给 GameCore 解码 + 校验；校验失败报出具体字段并沿用上一份有效配置（内置配置都无效时启动即报错） | 方便手改、改一处即生效；GameCore 不碰 Bundle 与文件系统 | ✅ 文件已建 / 📐 加载 M1 |
| A13 | **屏幕适配**：默认放扩展屏（任一非主屏）底部，无扩展屏回退主屏；监听屏幕参数变化即时重排；设置面板支持手动选屏、牧场长度 50/75/100% 与水平位置左/中/右 | 外接屏通常是玩家主工作区，牧场默认不占主屏；但重排在 M0.5 就要做，否则外接显示器即错位 | ✅ M1 / ✅ M3 |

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
│                 ├──> UI/     (AppKit：商店、牧场、设置面板)    │
│                 ├──> Window/ (NSPanel、屏幕布局、菜单栏)       │
│                 └──> Persistence/ (存档文件 IO)               │
└──────────────────────────────────────────────────────────────┘
GameCore.framework：只 import Foundation，不知道上面任何一层的存在
```

依赖规则（违反即为架构缺陷）：
1. **GameCore** 不 import AppKit/SpriteKit/SwiftUI/Combine，不访问 Bundle、FileManager、`Date()`、全局随机数。
2. **Render / UI** 只读 GameCore 的状态快照与事件，写操作一律通过 `GameSession.send(_:)` 发命令。
3. **Render 与 UI 互不引用**，需要联动（如右键动物打开牧场面板并选中它）时经由 GameSession 的回调路由。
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
│   │   ├── PanelController.swift     ✅ 条状区域布局、显示/隐藏、穿透轮询、渲染暂停
│   │   ├── ScreenLayout.swift        ✅ 计算目标屏幕与条带 frame（纯函数，便于以后支持多屏/边缘）
│   │   └── StatusItemController.swift✅ 菜单栏
│   ├── Render/
│   │   ├── RanchSKView.swift         ✅ 可交互判定
│   │   ├── RanchScene.swift          ✅ 场景与分层容器、牧场条布局
│   │   ├── WorldPresenter.swift      📐 状态快照/事件 → 节点增删改（按实体 id 对账）
│   │   ├── Nodes/                    📐 AnimalNode ✅（待迁入）、CoinNode、FoodNode、PoopNode、BubbleNode、HouseNode（小屋 HUD）、LampNode、FacilityNode
│   │   ├── Behavior/                 📐 AnimalBehavior（待机/闲逛/睡觉/去吃/跟随，见 7.3）
│   │   ├── Input/                    📐 GestureRecognizer（点击/长按拖拽/右键/中键）、InputMode（普通/投喂/用药）、FollowController
│   │   ├── SpriteCatalog.swift       📐 纹理名解析、品质变体回退、atlas 预加载
│   │   └── PixelScale.swift          ✅ 整数倍缩放与像素吸附
│   ├── UI/                           📐 AppKit 浮动面板
│   │   ├── FloatingPanelController.swift   通用：锚定牧场条上方、点外部关闭
│   │   ├── ShopViewController.swift        动物/物品分页（完整版加设施/装饰）
│   │   ├── PastureViewController.swift     动物列表 + 详情 + 放归
│   │   ├── SettingsViewController.swift
│   │   └── WelcomeBackViewController.swift
│   ├── Persistence/
│   │   └── SaveStore.swift           📐 读写文件、原子写、备份轮换
│   └── Resources/
│       ├── Data/balance.json5        ✅ 全部游戏数值（带注释，唯一来源）
│       └── Assets.xcassets/          📐 AppIcon、<animal>.spriteatlas、ui.spriteatlas
├── GameCore/                         📐 framework target（同步文件夹）
│   ├── Model/                        GameState、AnimalState、GroundItem（金币/便便/食物）、Quality、ID 类型
│   ├── Config/                       GameConfig 与各 Spec、ConfigValidator、NewGameFactory
│   ├── Engine/                       GameEngine、GameCommand、GameEvent、GameError
│   ├── Systems/                      Growth、Feeding、Production（钱袋）、Care、Slot、Unlock、Breeding、Facility（纯函数/值类型）
│   ├── Simulation/                   OfflineSimulator
│   ├── Persistence/                  SaveCodec（编解码 + schemaVersion 迁移，纯函数）
│   └── Support/                      RandomSource、SeededRandom
└── GameCoreTests/                    📐 单测 target（无宿主 App）
```

说明：`Resources/` 下的文件经同步文件夹自动进入 Copy Bundle Resources，且**默认平铺进 bundle 根目录**（已实测 `balance.json5` 位于 `Contents/Resources/balance.json5`），因此资源文件名必须全局唯一；素材统一走 xcassets 规避此问题。

## 五、核心数据流

### 5.1 一次交互（以"点击动物抚摸"为例）

```
mouseDown（RanchScene）
  → GestureRecognizer 判定为 tap，命中 AnimalNode(id)
  → session.send(.tapAnimal(animalID))
  → GameEngine.apply(.tapAnimal, now)  —— 收取钱袋、刷新抚摸加成 → 返回 [.walletChanged, .animalPetted(id), .animalStatusChanged(id)]
  → GameSession 标记 dirty，把事件广播给 WorldPresenter / 已打开的 UI 面板
  → WorldPresenter：AnimalNode 播放爱心动画与金币飞向小屋；小屋金币牌与牧场面板（若打开）刷新数值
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

启动读档时同样走 `gap > 60s` 分支完成离线结算，并产生一个 `.offlineSettled(summary)` 事件；App 层只用它在日志里留痕，**不弹"欢迎回来"**（2026-11-03 用户决定，弹窗仅保留给调试菜单"模拟离线"）。

### 5.3 GameCore 对外接口（草案）

```swift
public final class GameEngine {
    public init(config: GameConfig, state: GameState, random: RandomSource)
    public private(set) var state: GameState
    public func apply(_ command: GameCommand, now: Date) -> Result<[GameEvent], GameError>
    public func tick(now: Date) -> [GameEvent]
}

public enum GameCommand {
    // 商店与栏位
    case buyAnimal(speciesID: String, quality: Quality)
    case release(AnimalID)
    case buySlot
    case setQuickFood(itemID: String)
    // 牧场交互（GDD 3.3~3.5）
    case tapAnimal(AnimalID)                  // 收取钱袋 + 抚摸
    case dropFood(itemID: String)             // 投喂模式下点击牧场，扣钱并生成地面食物
    case useMedicine(AnimalID, itemID: String)
    case treatAllSick(itemID: String)         // 一键治疗所有生病动物
    case pickUp(GroundItemID)                 // 金币划过拾取 / 便便点击清理
    case dragStep(AnimalID)                   // 拖拽期间每 0.5s 一次，从钱袋掉币
    // M3
    case buyFacility(facilityID: String)
    case upgradeFacility(facilityID: String)
    case buyDecoration(itemID: String, xPercent: Double)
    case removeDecoration(itemID: String)
}

public enum GameEvent {
    case walletChanged
    case animalAdded(AnimalID), animalRemoved(AnimalID), animalGrewUp(AnimalID)
    case animalStatusChanged(AnimalID)        // 饱腹/健康/生病/钱袋/抚摸加成变化
    case animalPetted(AnimalID)
    case groundItemSpawned(GroundItemID), groundItemRemoved(GroundItemID)
    case foodAssigned(GroundItemID, to: AnimalID)   // Render 让该动物跑向食物
    case foodEaten(GroundItemID, by: AnimalID)
    case unlocksChanged
    case facilityChanged(String)
    case decorationAdded(DecorationID), decorationRemoved(DecorationID)                       // 新食物/动物解锁
    case facilityChanged(String)              // 买了设施或升级
    case offlineSettled(OfflineSummary)
}
```

表现层的同步策略：**启动/读档时按快照全量建节点，之后只吃增量事件**；WorldPresenter 以实体 id 维护 `[ID: SKNode]` 字典，事件里只带 id，具体数据回查 `engine.state`，避免事件携带过期数据。

**谁决定"吃到食物"**：GameCore 在分配食物时就定好 `eatAt = now + 3s`，到点由 tick 结算，不等表现层回报"走到了"。表现层只负责在 3 秒内把动物动画到食物处（距离远就跑快点）。这样牧场隐藏、渲染暂停时投喂照样生效，规则也可单测。

### 5.4 实体归属

| 实体 | 归属 | 是否存档 |
|---|---|---|
| 金币余额、动物（名字/品种/品质/成长/饱腹/健康/钱袋/加成截止时间）、栏位数、快捷食物、养成成年计数（解锁用）、设施等级与统计 | GameCore | 是 |
| 心情（开心/普通/饿了/难受） | GameCore 派生计算 | 否（GDD 3.10） |
| 地面金币、便便、食物（id、所属/分配动物、生成时间、吃到时间） | GameCore | 是 |
| 动物与地面物品的 x 坐标、朝向、行走目标、拖拽/跟随状态、动画帧 | Render | 否（读档后随机落位） |
| 输入模式（普通/投喂/用药） | Render | 否 |
| 窗口位置/显示状态、牧场收起状态、面板开关 | Window / UI | M4 起存 `UserDefaults` |

地面物品与位置的衔接：GameCore 只说"动物 A 掉了一枚金币 #42""生成了食物 #43"，落点由 Render 决定——金币取动物当前位置，食物取玩家点击位置（Render 在发 `dropFood` 前记下点击 x，收到 `groundItemSpawned` 时使用）。

## 六、存档

- 路径：`~/Library/Application Support/DesktopRanch/save.json`，上一份成功存档保留为 `save.bak.json`。
- 格式：`{ "schemaVersion": 1, "savedAt": "...", "state": { ... } }`，日期用 ISO8601。
- 写入：`JSONEncoder` 在主线程编码出 `Data` → 后台串行队列 `write(to:options: .atomic)`；成功后再轮换备份。
- 触发：状态 dirty 时每 30s 一次；`applicationWillTerminate`、系统即将休眠、牧场隐藏时立即一次。
- 读取：主存档解码失败 → 尝试备份 → 仍失败则把坏文件改名为 `save.corrupt-<时间戳>.json` 保留现场，再开新档并在菜单栏提示。**永不静默覆盖坏档。**
- 迁移：`SaveCodec` 按 `schemaVersion` 逐级执行 `migrate_v1_to_v2` 等纯函数；每次改 `GameState` 结构必须同时加迁移和对应单测。

## 七、渲染与输入

- **场景分层**（zPosition）：地面 -10、装饰/设施 0、便便与食物 5、动物 10、金币 15、头顶气泡与特效 20、小屋与路灯 HUD 100。
- **点击穿透**：SKView 走 Metal 渲染，透明像素**不会**让窗口服务器放行点击，`hitTest` 返回 nil 也只会吞掉事件。实际机制是面板默认 `ignoresMouseEvents = true`，`PanelController` 以 20Hz 轮询 `NSEvent.mouseLocation`，光标落在可交互节点上才切为接管；按住鼠标期间保持接管以免拖拽中断。判定入口 `RanchSKView.isInteractive(at:)` → `RanchScene.interactiveNode(at:)`；可交互节点通过协议或 `name ∈ {"animal","pickup","facility","decoration","ui"}` 判定，**不允许按实例引用判定**（M0 的 `=== animal` 写法已移除）。新增可点元素必须进入这套判定。
- **输入模式**（Render 持有的小状态机）：
  - 普通模式：只有可交互节点接管鼠标，其余穿透。
  - 投喂/用药模式：**整条牧场接管鼠标**（光标在牧场条内即不穿透），光标换成食物/药品图标；左键点牧场空地撒食、点动物用药；右键、Esc、点小屋退出。离开牧场条或 10 秒无操作自动退出，避免长时间挡住下层窗口。
- **划过拾取**：地面金币不需要接管鼠标。`PanelController` 的 20Hz 轮询已拿到光标位置，顺带检测是否落在金币节点上，命中即发 `.pickUp`。
- **手势**（GDD D5）：
  - 左键：按下后 0.25s 内且位移 < 4pt 抬起 = tap（动物→`.tapAnimal`，便便→`.pickUp`，小屋/路灯→对应 UI）；否则进入拖拽，拖拽期间每 0.5s 发一次 `.dragStep`。
  - 右键 `rightMouseDown`：动物上打开牧场面板并选中该动物；投喂/用药模式下退出模式。
  - 中键 `otherMouseDown`（buttonNumber == 2）：切换跟随。跟随期间在 `update` 中读 `NSEvent.mouseLocation`（无需辅助功能权限），x 方向限制在牧场条内。
  - 左键拖拽设施/装饰：调整地面摆放位置。装饰松手后发 `.moveDecoration` 写入 `xPercent`（存档）；设施位置目前只存在本次运行内。
  - 拖拽一旦在本窗口按下，后续 drag 事件即使移出命中区域也会继续送达，无需全局监听。
- **像素规范**：素材 1px = `PixelScale.unit`（3pt）；节点最终位置四舍五入到整 pt；所有纹理 `.nearest`。
- **性能策略**（红线：常驻 CPU < 1%，内存 < 100MB）：
  1. 牧场隐藏、窗口被完全遮挡（`occlusionState`）、锁屏、休眠 → `skView.isPaused = true`。
  2. 空闲降帧：光标不在牧场条内且超过 10s 无交互降到 10fps；光标进入牧场条、投喂/用药模式或中键跟随时恢复 30fps。纯降帧实测：Release 空闲 5fps 2.2%、10fps 约 3.9%，未达 1% 红线；暂停渲染可到 0.33%，但会冻结画面，用户已确认暂不采用。
  3. 走动用 `SKAction` 驱动而非每帧手算；`update` 中只保留跟随等必须逐帧的逻辑。
  4. 同屏 sprite 预算约 70 个（GDD 第五节）；地面金币上限 30、食物上限 12、便便每只 5（GDD 3.3~3.5）。
  5. 每个里程碑验收都要用 `ps`/活动监视器实测并把数据写进 README。

### 7.1 牧场条布局（GDD D10）

```
 ┌───────────────────────────────── 牧场条（宽 = 屏幕可见宽度，高 120pt）─────────────────────────────────┐
 │ 🏮                                                                                     ┌─[▸]──────┐ │
 │ 路灯                    动物活动区（x 范围不含路灯与小屋）                              │ 🪙 1,234 │ │
 │ 24pt                                                                                   │ 🥕 快捷   │ │
 │                                                                                        │  小屋    │ │
 │▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁ 草地 9pt ▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁│  ~72pt   │ │
 └─────────────────────────────────────────────────────────────────────────────────────────┴──────────┘─┘
```

- **竖直方向**：草地 9pt；动物脚底贴草地顶边，最大体型 20px × 3 = 60pt；上方留约 45pt 给跳跃、头顶气泡（钱袋/饿了/难受）与金币掉落弧线。条高保持 120pt。
- **小屋**（右侧，高 0.7×牧场高、宽约 127pt，贴地）：小屋本体即弹窗开关（点击开/关统一弹窗，记住上次 tab）。烟囱上方常驻快捷食物图标（冒充烟圈，上方两枚烟圈循环上升淡出），点击进投喂模式。金币数字只在统一弹窗标题栏展示，不常驻小屋（D10 用户决定）。
- **路灯**（左侧，高 0.45×牧场高、宽约 21pt）：点击后牧场收起，只保留路灯；再点展开。收起时窗口缩到路灯大小，不再遮挡任何区域。
- **动物活动区** = 条宽 − 路灯 − 小屋 − 两侧各 8pt 边距；**动物不得进入小屋和路灯区域**（修原作痛点）。
- 小屋与路灯节点名为 `ui`，常驻接管区域只有这两块 + 动物 + 便便。

### 7.2 统一弹窗（AppKit，GDD D10）

商店/牧场/设置合并为一个统一弹窗（1000×500pt 固定尺寸，默认屏幕居中、按住空白处可拖动，非激活 NSPanel），标题栏（标题 + 金币 + 关闭按钮）下分段 tab：

| tab | 内容 | 版本 |
|---|---|---|
| 牧场（默认） | 左侧正方形栏位网格（动物头像 idle_0 + 名字 + 生病角标，空格显示「空」，未解锁格显示价格可点扩建；按当前单次产币从低到高排列，同产出按入场顺序），右侧详情（GDD D7 全部字段 + 习性文案 + 放归按钮）；顶部显示栏位 x/30 与扩建按钮 | M1 / M4 |
| 商店 | 五分段：动物（左物种列表 + 右详情：头像、习性、成长/产出/钱袋、品质星级分段选择与购买，栏位满时按钮变"扩建栏位"）、物品（食物与药品，含"设为快捷"、未解锁显示条件）、装饰、设施、扩建 | M1 / M2 / M4 |
| 设置 | 置顶开关、纯净模式、牧场高度（小/中/大）、长度、水平位置、动物大小、显示屏幕、重置存档（二次确认） | M2 |
| 欢迎回来 | 覆盖式内容（不占 tab）：离线时长、离线收益、期间成年的动物。**2026-11-03 起正式路径不再自动弹**，仅调试菜单"模拟离线"触发 | M1 |

- **打开方式**：点击小屋本体开关弹窗（`GameUIRequest.togglePanel`：已开即关、未开即开，恢复上次停留的 tab，关了再开也记住）；右键动物打开统一弹窗并切到牧场 tab、选中该动物。tab 内容控制器在面板存活期间缓存复用，切换不重建（保留各自选中态）。
- **关闭方式**：右上角 X 或 Esc——只主动关闭才消失，点击面板外不关（2026-11-01 用户决定）；牧场窗口隐藏时弹窗连带关闭。
- 例外：设置里的"重置存档"是不可恢复操作，确认时临时激活 App 弹 NSAlert，要求原样输入「重置存档」；确认/取消后立即恢复非激活状态。这是唯一允许键盘输入的入口。
- 动物头像/商店图标直接用 `NSImage(named:)` 加载 asset catalog 的 imageset（`AnimalAvatar.image(speciesID:isAdult:)`）。
- 视觉：基础版用系统控件 + 暖色背景（木纹色系），不追求像素皮肤；M4 再评估自绘。

### 7.3 动物行为（表现层状态机）

规则状态（成长、饱腹、生病）来自 GameCore，行为状态只在 Render：

| 行为 | 触发 | 表现 |
|---|---|---|
| 待机 | 默认，持续 2~5s | idle 动画 |
| 闲逛 | 待机结束 60% 概率 | 随机选活动区内目标点，按品种速度移动；兔子/史莱姆跳跃位移 |
| 睡觉 | 待机结束 15% 概率，持续 20~60s | sleep 动画 + Zzz；被点击时惊醒 |
| 恋空（飞行种） | 落地歇脚结束 | 95% 立即再次起飞（歇脚仅 0.3~0.8s 触地即走），5% 落地小动作；不进睡觉分支 |
| 喜竹（大熊猫） | 闲逛选点 | 场上有竹林装饰（fence/sign）时 60% 走到竹林旁 ±36pt 落脚，常触发坐吃竹子（play2）；无竹林时正常随机 |
| 胆小（史莱姆） | 每帧检测被其他物种碰到 | 朝远离方向强制闲逛 44~88pt；同类不触发，进食/被拖拽/跟随/移动中不触发 |
| 不喜动（乌龟） | 行为决策（替代通用 60/15/25） | 15% 睡觉；剩余 85% 归一化为 50% 静止（待机 2~5s）、20% 无目标移动、30% 追最近的史莱姆 8~16s（逐帧朝史莱姆实时位置以极慢速度靠拢，史莱姆跑远就跟丢重决策）；场上无史莱姆时退化为无目标移动 |
| 挠痒/小动作 | 待机结束 25% 概率 | 一次性动作，无专用帧时用代码动画（抖动/转身） |
| 去吃 | `foodAssigned` | 中断当前行为，在 eatAt 前跑到食物处，到点播 eat 动画 |
| 被拖拽 | 左键拖拽 | 跟随光标 x，y 抬离地面 6pt，松手落地弹一下 |
| 跟随 | 中键切换 | 跟随光标 x，速度上限为闲逛速度 × 2.5 |
| 生病 | health < 50 | 闲逛概率减半、速度 × 0.6、头顶难受气泡 |

- 速度（pt/s）：行走 40、跳跃 50、慢走 20、飞行 45、极慢 10。
- 飞行高度：飞鸟类每次移动开始时按物种范围随机取一个固定巡航高度（比例基于可用高度：上限为贴图顶部留 6pt 防裁切，随牧场高度设置 100/120/150 缩放；鲸鱼 50%～100%，鹦鹉 30%～70%），整段移动保持该高度、不再上下浮动；待机、睡觉、进食落地。起飞/落地沿朝向 45° 斜线（水平/垂直分量同速），路径速度 = 飞行移动速度（鹦鹉 45pt/s；鲸鱼每次飞行在正常速度的 30%～50% 间随机约 13.5～22.5pt/s，且移动贴图帧间隔 ×2 即尾巴扇动频率减半；生病 ×0.6）；目标太近时按 45° 自动降低巡航高度，空中被打断时沿朝向 45° 滑降。中键跟随落地后再起飞会重抽高度与速度（高度变化仍用 0.45s 缓动补间以保持跟手）；拖拽时保持抓起瞬间的高度，不瞬移。
- 多只动物允许重叠；每只随机分配 0~6pt 的纵深偏移，zPosition 按偏移排序，制造前后层次。
- 幼崽与成年用不同尺寸的素材（GDD 3.2），成年瞬间播放一次放大弹跳特效。
- 大熊猫特例：静止时在待机 / 吃竹子（play2）/ 挥手玩耍（play）间随机；行走时在两脚走（walk）/ 四肢快爬（crawl）/ 缓慢滚一周（roll）间随机。roll 用抱团帧绕自身中心自转 360°，滚完即停。图集没有独立睡姿，所以大熊猫不进睡觉分支（否则会停在翻滚行开头两帧，像滚到一半卡住）。
- 动作切换全部用 `SKAction` 序列驱动，不在 `update` 里逐帧算。

### 7.4 素材规格（M2 正式素材，M1 用占位色块按同尺寸替身）

- 画布：每只动物按 GDD 3.2 的像素尺寸，透明背景 PNG，脚底贴画布底边，水平居中。
- 动作与帧数：idle 2 帧、walk 4 帧（跳跃类为 hop 4 帧）、sleep 2 帧、eat 2 帧；可选 play / play2（两种玩耍）、roll（第二种移动姿态）与 fly（鸟类飞行扇翅 4 帧，移动时替代 walk）。目前只有大熊猫配齐，且改用独立动作图集：idle / walk / crawl / roll / play / play2 / eat 各 8 帧（图集无睡姿，大熊猫不睡觉）；roll 取图集抱团帧，由节点自转补足 360°（侧身滚一周）。happy、sick、被拖拽用代码动画 + 通用气泡。
- 画风：`balance.json5` 的 `animals[].art` 为 `pixel`（默认，最近邻过滤）或 `smooth`（线性过滤，适合非像素重绘素材，如大熊猫）。
- 命名（atlas 内）：`<species>_<stage>_<action>_<frame>`，如 `rabbit_adult_walk_0`、`rabbit_baby_idle_1`；彩色变体加 `_rainbow` 后缀：`<base>_rainbow`，缺失时回退普通贴图（目前仅史莱姆有彩色变体，其余动物暂无）。
- 1~4 星共用同一套贴图，星级只在 UI 与头顶标识体现；5 星彩色用专属贴图（GDD 3.1）。
- 每只动物一个 `<species>.spriteatlas`；通用元素（金币、便便、食物、气泡、小屋、路灯、图标）放 `ui.spriteatlas`。
- 调色板：每只动物不超过 12 色，外轮廓用深色描边，保证在浅色/深色桌面壁纸上都清晰。
- AI 生成素材的提示词与修帧记录写进 `ASSETS_CREDITS.md`。

## 八、窗口与系统集成

- `RanchPanel`：`.borderless + .nonactivatingPanel`、`.statusBar` 层级、`canJoinAllSpaces + fullScreenAuxiliary + stationary`。✅
- 屏幕：`ScreenLayout.targetScreen` 默认取**扩展屏**（`NSScreen.screens` 中除主屏外的第一块），没有扩展屏时回退 `screens.first`（带菜单栏的主屏）；**不用 `NSScreen.main`**——后者是"当前焦点窗口所在屏幕"，切换 App 时牧场会乱跳（M0 隐患已修）。已监听 `NSApplication.didChangeScreenParametersNotification` 重算 frame（插拔显示器即时换屏），场景 `didChangeSize` 中重排地面与动物活动范围；刘海屏不受影响（牧场在底部）。Dock 自动隐藏时 `visibleFrame` 会变化，同样走重排。
- 牧场长度/位置（设置面板）：宽度 50/75/100%、水平位置左/中/右，统一由 `ScreenLayout.stripRect` 计算；浮动面板锚定牧场条右边缘，缩窄/移动时跟着走；收起态路灯跟随牧场左边缘。
- 置顶开关（设置面板）：关闭时牧场层级降为 `.normal`，可被其他窗口盖住（原作同款"Pin Window"）。
- 浮动面板（商店/牧场/设置）：同为非激活 NSPanel，层级与牧场一致，出现在牧场条上方；关闭方式为关闭按钮、Esc、点击面板外（本地事件监听）。因不激活 App，**面板内不放需要键盘输入的控件**；如未来必须输入（如给动物起名）再评估临时激活。
- 开机自启（M4）：macOS 12 无 `SMAppService`，用 `SMLoginItemSetEnabled` + 内嵌 helper 成本过高，**优先方案是在设置里引导用户手动加入"登录项"**，自用场景足够。

## 九、测试与验证

| 层 | 方式 | 要求 |
|---|---|---|
| GameCore | `GameCoreTests` 单测（XCTest，无宿主） | 每个 System、离线结算、存档迁移、配置校验都有单测；用固定种子与注入时间 |
| 配置 | 单测里加载真实 `balance.json5` 跑 ConfigValidator | 防止手改改坏 |
| 经济 | `EconomySimulationTests`：用贪心策略机器人（饱腹 < 50 就喂最便宜食物，能买就买最贵可买动物，栏位满先扩建）在注入时钟下快进模拟 | 断言 `balance.json5` 中 `targets` 段的目标；失败信息给出实际达成时间，便于判断是调数还是调目标 |
| Render/UI | 人工验证 | 本机无屏幕录制/辅助功能权限，**需用户肉眼确认**，不得声称已截图验证 |
| 性能 | `ps -o %cpu,rss -p <pid>` 采样 | 每个里程碑记录空闲/交互两种状态 |

命令：
```bash
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Debug build
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch test   # 单元测试（GameCoreTests）
```

### 9.1 日志

- App 层统一用 `os.Logger`（macOS 11+），subsystem `com.kaixin.DesktopRanch`，分类：`app`、`save`、`config`、`session`、`render`。
- GameCore 不打日志（它只依赖 Foundation，也不应有副作用），错误通过 `GameError`/校验结果返回，由 App 层记录。
- 必记：存档读写失败与回退、配置校验失败、离线结算汇总、屏幕重排、渲染暂停/恢复。tick 与每次交互不记（量太大）。
- 朋友反馈问题时的取证：`log show --predicate 'subsystem == "com.kaixin.DesktopRanch"' --last 1h`，再附上存档文件。

### 9.2 调试菜单（仅 Debug 构建，`#if DEBUG`）

菜单栏图标下追加"调试"子菜单：+100,000,000 金币、时间快进 ×60（注入时钟倍率）、模拟离线 24 小时、所有幼崽立即成年、所有动物饱腹清零、打开存档目录、重置存档、**导出配置到覆盖目录**、**重新加载配置**。Release 构建不编译这些代码。

## 十、里程碑（工程视角，玩法需求见 GDD 第四节）

| 里程碑 | 工程内容 | 验收 |
|---|---|---|
| M0 技术验证 ✅ | 透明置顶条 + 占位精灵 + 点击穿透 + 菜单栏 | 已完成 |
| M0.5 工程基建 ✅ | 补 `.gitignore`；新增 GameCore framework 与 GameCoreTests target 并加入共享 scheme；穿透判定改为按名称/协议；隐藏/遮挡时暂停渲染；屏幕参数变化重排 | `build` 与 `test` 均通过；隐藏牧场后 CPU 0.0%；多屏/Dock 重排待肉眼确认 |
| M1 核心循环 ✅ | GameCore 模型/引擎/饱腹投喂/成长/钱袋产币/栏位/离线结算/存档；Data JSON（兔子、小猫、狐狸）；小屋 HUD、输入模式、WorldPresenter、动物行为；商店/牧场/欢迎回来面板；调试菜单 | GDD M1 验收通过（用户实机确认）+ 63 个单测 + 重启不丢档 |
| M2 照料与互动 + 素材（= 基础版 v1.0） ✅ | 便便/健康/药品、拖拽掉币、中键跟随、路灯收起、设置面板；鹦鹉/羊驼/大熊猫；SpriteCatalog + 正式素材 | 单测通过，性能已记录；画面由用户确认后再合入 `main` 并打 `v1.0.0` |
| M3 扩展 📐 | 设施三件套、剩余 3 种动物、牧场长度/位置调节、装饰已落地；待实机验收与性能复测 | GDD M3 验收 |
| M4 打磨与打包 | 音效、设置面板（UserDefaults）、登录项引导、Universal Release 打包脚本 | 在一台 Intel/macOS 12 机器上实测可运行 |

## 十一、数据模型与配置 Schema

### 11.1 GameState（存档主体，schemaVersion 4）

```swift
public struct GameState: Codable, Equatable {
    public var wallet: Int
    public var lifetimeEarned: Int               // 统计用，图鉴/成就预留
    public var unlockedSlots: Int
    public var adultsRaised: Int                 // 累计养成成年数，食物解锁用（GDD 3.3）
    public var quickFoodID: String
    public var animals: [AnimalState]
    public var groundItems: [GroundItem]
    public var facilities: [String: FacilityState]   // key = facilityID，M3
    public var decorations: [DecorationState]         // M3，纯装饰
    public var nextEntityID: UInt64              // 动物/地面物品/装饰共用的自增 id
    public var lastTickAt: Date
}

public struct AnimalState: Codable, Equatable {
    public let id: AnimalID                      // UInt64 包装类型
    public let speciesID: String
    public let quality: Quality
    public var name: String
    public var grownSeconds: Double              // 已成长秒数
    public var fullness: Double                  // 0...100
    public var health: Double                    // 0...100
    public var storedCoins: Int                  // 钱袋
    public var coinProgress: Double              // 距下一次产币已过秒数
    public var coinRemainder: Double             // 面值小数累积（A10）
    public var poopCountdown: Double             // 距下次产便秒数
    public var petBuffUntil: Date?
}

public struct DecorationState: Codable, Equatable {
    public let id: DecorationID
    public let itemID: String
    public var xPercent: Double                  // 0...1，动物活动区宽度百分比
}

public struct GroundItem: Codable, Equatable {
    public enum Kind: Codable, Equatable {
        case coin(value: Int)
        case poop(owner: AnimalID)
        case food(itemID: String, assignedTo: AnimalID?, eatAt: Date?)
    }
    public let id: GroundItemID
    public var kind: Kind
    public let spawnedAt: Date
}
```

约定：
- 派生值不存储：成年与否 = `grownSeconds >= spec.growthSeconds`；钱袋容量 = 配置 × 品质倍率；心情由 `petBuffUntil`、`fullness`、`health` 推出；生病/停产由 `health` 推出；食物解锁由 `adultsRaised` 推出。
- 游戏开始时的初始状态（赠兔、初始金币、快捷食物）由配置生成，不硬编码在代码里。
- 计时字段一律用"已过秒数/倒计时秒数"，不存绝对时间（抚摸加成、食物吃到时间除外，它们天然依赖真实时间），这样 tick 与离线结算只需推进 dt。
- id 用自增 `UInt64` 而非 UUID：JSON 更短、调试可读、确定性测试更简单。

### 11.2 数值配置 `balance.json5` ✅

**单文件、带注释、唯一来源。** 文件本身即文档：每个字段旁有中文注释说明含义与单位，这里只记工程规则，不重复字段清单。

| 分段 | 内容 |
|---|---|
| `start` / `slots` | 开局金币、赠送动物、快捷食物；免费栏位与扩建价格（栏位上限 = 免费数 + 价格个数） |
| `quality` | 价格底数、5 档品质的产币倍率、可否购买 |
| `animals` | 9 种动物：启用开关、价格、成长分钟、产币、钱袋容量、便便间隔、移动方式、素材尺寸、习性文案 habits |
| `fullness` / `items` / `food` | 饱腹规则；食物、药品（价格、效果、解锁条件）；地面食物上限与进食延迟 |
| `coins` / `health` | 产币倍率与地面上限、拖拽掉币；便便与健康规则 |
| `offline` / `release` | 离线判定、效率与上限；放归返还比例 |
| `facilities` | M3 设施（数组下标 = 等级）：金钱蜂巢 beeCounts、布谷屋 feedBelow/feedPerFoodMax |
| `decorations` | M3 纯装饰：收回返还比例、装饰列表（价格、像素尺寸） |
| `names` / `targets` | 名字池；经济模拟测试的节奏目标（不影响游戏） |

**格式**
- JSON5：`JSONSerialization` 的 `.json5Allowed` / `JSONDecoder.allowsJSON5`，macOS 12 起可用，无需依赖。
- **字段用人类直觉单位**（分钟、小时、百分比、"每 N 秒产 M 个"），由 GameCore 的配置解码层统一换算成内部的秒与每秒速率；GameCore 其余代码只认换算后的 `GameConfig`。
- 顶层 `version`：结构变更（增删改字段名）时 +1，解码器对旧版本给出明确报错。纯数值修改不动版本号。
- 新增字段必须带注释写清含义与单位。

**加载与覆盖（App 层 `ConfigLoader`）**
1. 读内置 `Bundle.main` 的 `balance.json5`。
2. 若存在 `~/Library/Application Support/DesktopRanch/balance.json5`，**整份**改用它（不做字段级合并，避免"改了没生效"的困惑），并在日志与调试菜单里标明"使用外部配置"。
3. 交给 GameCore 解码 + ConfigValidator。失败时：外部配置出错 → 提示出错字段、回退内置；内置也出错 → 启动报错（只会发生在开发期）。
4. 调试菜单"重新加载配置"：重新执行 1~3，成功则热替换 `GameEngine` 的配置，存档状态不变；失败则保持当前配置并提示。

**ConfigValidator 校验**：id 唯一；引用存在（赠送动物、快捷食物）；价格/时长/数量为正；百分比在 0~100；品质必须齐 5 档；设施等级数组非空；名字池非空；动物习性文案 habits 非空。报错信息要指明路径，如 `animals[2].growthMinutes 必须 > 0`。

**与 GDD 的关系**：GDD 第三节是设计初值与意图，配置是现行值，两者不一致不算错误，不要求同步。改规则（新增机制、改公式）才需要先改 GDD。

## 十二、实施拆解

每一步是一个独立提交，提交前须 build（M0.5 第 3 步起还要 test）通过。

### M0.5 工程基建
1. 新增 `.gitignore`（`xcuserdata/`、`*.xcuserstate`、`DerivedData/`、`build/`、`.DS_Store`）。
2. 穿透判定按名称：`interactiveNode(at:)` 改为识别 `animal`/`ui`/`pickup`，去掉对单例 `animal` 的引用；场景支持多只占位动物（临时放 3 只验证）。
3. 新增 `GameCore` framework 与 `GameCoreTests` target，更新共享 scheme 的 Build/Test 条目；GameCore 放一个最小 `RandomSource` 与对应单测，跑通 `xcodebuild test`。
4. 渲染暂停：牧场隐藏、窗口完全遮挡、锁屏、休眠时 `skView.isPaused = true`。
5. 屏幕参数变化重排：抽出 `ScreenLayout`，监听屏幕变化，场景 `didChangeSize` 重排地面与活动范围。
6. 实测 CPU/内存写进 README 性能记录，勾选 M0.5。

### M1 核心循环（占位美术）
1. GameCore：模型 + `balance.json5` 解码（人类单位 → 内部秒/每秒换算）+ ConfigValidator + 新游戏初始状态 + 单测；App 侧 `ConfigLoader`（内置 + 外部覆盖）。
2. GameCore：`GameEngine` 骨架 + 购买/栏位/放归 + 饱腹衰减与成长 + 单测。
3. GameCore：撒食与食物分配、钱袋产币/溢出/收取/抚摸、划过拾取、地面上限 + 单测。
4. GameCore：OfflineSimulator + SaveCodec + EconomySimulationTests（校验 GDD 3.9 前两条）。
5. App：`GameSession`（1s tick、命令分发、事件广播）+ `SaveStore` + `SystemEventsObserver` + 日志 + 调试菜单。
6. Render：牧场条布局（小屋 HUD、活动区）+ `WorldPresenter` 按 id 对账 + 动物行为状态机（待机/闲逛/睡觉/去吃）+ 金币/食物节点 + 头顶气泡。
7. Render：输入模式（普通/投喂）+ 划过拾取 + 点击收取；`PanelController` 穿透逻辑支持"整条接管"。
8. UI：`FloatingPanelController` + 小屋展开菜单 + 商店（动物、物品、扩建）+ 牧场面板（列表、详情、放归）+ 欢迎回来。
9. 验收：开局到买狐狸可玩通、重启不丢档、离线结算正确、性能记录、勾选 M1。

### M2 照料与互动 + 素材（完成即基础版 v1.0）
1. GameCore：便便、健康、生病/停产、药品 + 单测；EconomySimulationTests 加入照料成本。
2. Render/UI：便便节点与点击清理、用药模式、难受/饿了气泡、详情面板健康字段。
3. Render：拖拽（`.dragStep` 掉币）、中键跟随、右键打开牧场面板并选中。
4. Window/Render：左侧路灯收起/展开（窗口缩放到路灯大小）。
5. UI：设置面板基础项（置顶、牧场高度、屏幕选择、重置存档）。
6. Data：启用鹦鹉、羊驼、苹果、蜂蜜蛋糕。
7. 素材：`SpriteCatalog` + 各 spriteatlas 接入，按第 7.4 节规格替换全部占位；`ASSETS_CREDITS.md` 登记。
8. 验收：GDD M2 验收、性能记录、勾选 M2；经用户同意后合入 `main` 并打 `v1.0.0` 标签。

## 十三、版本控制约定

- 远端：`git@github.com:liuxinNumberOne/DesktopRanch.git`。
- 分支：**日常开发在 `dev`**，按第十二节一步一个提交；**`main` 只放里程碑验收通过的版本**，验收后由用户决定把 `dev` 合入 `main`，并在 `main` 上打标签（如 `m1`、`v1.0.0`）。
- 不在 `main` 上直接提交。
- 提交信息用中文，前缀标里程碑：`[M0.5] 点击穿透改为按节点名称判定`。
- 不提交：构建产物、`xcuserdata`、本地存档、未登记授权的素材。
- AI 协作者只在用户要求时提交或推送，不得自行 push、改历史或强推。

## 十四、风险

| 风险 | 影响 | 缓解 |
|---|---|---|
| 手写 `project.pbxproj` 新增 framework/test target 易出错 | 工程打不开或构建失败 | M0.5 单独一个提交完成，出错直接 git 回退，改后立即 build + test；备选方案：GameCore 暂留 App target 内、测试改用宿主测试（边界退化为约定约束） |
| SpriteKit 常驻 CPU 难以压到 1% | 违反性能红线 | 第七节的暂停/降帧策略；若仍不达标，评估空闲时完全停止渲染、仅在有动画时恢复 |
| 非激活面板的键盘与焦点行为 | 面板无法输入、Esc 不生效 | 面板内不放输入控件；Esc 用本地事件监听 |
| 缺少 `.gitignore` | Xcode 用户数据、构建产物混入提交 | M0.5 第一步补齐 |
| 数值平衡靠拍脑袋 | 节奏过快无聊、过慢劝退 | 经济模拟测试对照 `targets`；实际游玩时用外部覆盖配置 + 重新加载快速调手感 |
| 手改配置写错 | 游戏启动失败或行为异常 | ConfigValidator 指明出错字段；外部配置出错自动回退内置；改结构必须经代码同步 |
| 投喂/用药模式整条接管鼠标 | 模式期间挡住下层窗口 | 离开牧场条或 10 秒无操作自动退出；光标变成食物图标，模式状态一目了然 |
| 非激活窗口收不到键盘事件 | Esc 退出投喂、面板 Esc 关闭可能无效 | 以右键、点小屋、超时作为主要退出方式，Esc 只作锦上添花 |
| 朋友机器系统版本/架构多样 | 无法运行 | Universal 构建 + 在 macOS 12 Intel 实机验证 |
