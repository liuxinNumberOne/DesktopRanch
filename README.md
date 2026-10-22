# 桌面牧场 DesktopRanch

一款仿 Steam《动物栏：桌面牧场》(Tiny Pasture) 的 macOS 桌面放置养成游戏：屏幕底端一条像素牧场，买小动物、喂食互动、长大掉金币、拉粑粑会生病、可繁育扩建。**仅供自用与朋友分享，不发布、不商用。**

## 文档导航

| 文档 | 内容 | 权威范围 |
|---|---|---|
| [GDD.md](GDD.md) | 原作系统拆解、我方设计决策 D1~D7、全部数值表、里程碑玩法需求 | 玩法与数值 |
| [ARCHITECTURE.md](ARCHITECTURE.md) | 硬约束、架构决策 A1~A13、分层与依赖、数据流、存档、渲染与输入、测试、工程里程碑、风险 | 工程实现 |
| [AGENTS.md](AGENTS.md) | AI 协作者执行规则 | 协作流程 |
| [ASSETS_CREDITS.md](ASSETS_CREDITS.md) | 素材来源与授权登记 | 素材合规 |

## 玩法一览（详见 GDD）

- 屏幕底部常驻条状牧场，不遮挡工作，空白处点击穿透
- 金币购买动物 → 幼崽成长为成年 → 定时掉落金币 → 再购买，形成放置循环
- 喂食/抚摸加速成长并提高收益；动物会排泄，不及时清理会生病停产
- 繁育系统：同类 + 道具 → 稀有品质后代
- 设施自动化（自动清扫/喂食/拾取）、栏位扩建、装饰物

## 技术栈（已确定）

| 项 | 选择 |
|---|---|
| 语言/框架 | Swift 5 language mode，纯 AppKit + SpriteKit，不用 SwiftUI |
| 部署目标 | macOS 12 Monterey，Universal Binary（arm64 + x86_64） |
| 依赖 | 零第三方依赖 |
| 签名 | ad-hoc（Sign to Run Locally），不公证 |
| 存档 | Codable → JSON，`~/Library/Application Support/DesktopRanch/` |

架构概要：GameCore（纯 Foundation 逻辑层，独立 framework + 单测）↔ 命令/事件 ↔ Render（SpriteKit）/ UI（AppKit 浮动面板）/ Window（透明置顶条）。完整设计见 [ARCHITECTURE.md](ARCHITECTURE.md)。

## 美术方案

| 来源 | 用途 | 授权注意 |
|---|---|---|
| Kenney.nl | 素材主体 | CC0，可自由嵌入分发 |
| itch.io 免费像素包（如 Sprout Lands） | 补充 | 免费版多为"不可再分发"，嵌入前须逐个核对，登记进 `ASSETS_CREDITS.md` |
| OpenGameArt.org | 补充 | 只选 CC0/CC-BY，CC-BY 需署名 |
| AI 生成 | 自定义宠物 | 单帧立绘 → 少量手工修帧（idle 2 帧、walk 4 帧）→ 其余动作靠代码动画 |

红线：不得临摹/提取《动物栏：桌面牧场》原素材；玩法机制可借鉴，美术与文案必须原创。

## 里程碑

玩法需求见 GDD 第四节，工程内容与验收见 ARCHITECTURE 第十节。

- [x] **M0 技术验证**：透明置顶条状窗口 + 占位精灵走动 + 点击穿透 + 菜单栏控制
- [ ] **M0.5 工程基建**：git、GameCore framework + 单测 target、多实体穿透判定、隐藏时暂停渲染、屏幕变化重排
- [ ] **M1 核心循环**：商店明码购买 → 生长 → 掉币拾取 → 栏位扩建(4→12)/放归；存档/离线结算(50%、8h 上限)；右键详情
- [ ] **M2 互动与负反馈**：四种鼠标手势、喂食、便便/生病/药品、正式像素素材 + 第一只 AI 自定义宠物
- [ ] **M3 扩展**：繁育、设施四件套、装饰、多屏与贴边/长度调节
- [ ] **M4 打磨与打包**：音效、设置面板、登录项引导、Universal Release 打包

## 性能记录

红线：常驻 CPU < 1%，内存 < 100MB，渲染 30fps 上限。

| 里程碑 | 空闲 CPU | 交互 CPU | 内存 | 备注 |
|---|---|---|---|---|
| M0 | ~4% | - | - | 未做暂停/降帧 |

## 构建与运行

```bash
# 构建（Debug）
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Debug build

# 单元测试（M0.5 加入测试 target 后可用）
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch test

# Universal Release
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Release build
# 产物: DerivedData/.../Build/Products/Release/DesktopRanch.app → zip 发给朋友
```

也可直接用 Xcode 打开 `DesktopRanch.xcodeproj` 运行。启动后无 Dock 图标（LSUIElement），牧场出现在屏幕底部，菜单栏叶子图标可控制显示/隐藏与退出。

**朋友安装说明**：解压后首次打开需 右键 → 打开（ad-hoc 签名未公证），或执行 `xattr -d com.apple.quarantine DesktopRanch.app`。要求 macOS 12 及以上。
