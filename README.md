# 桌面牧场 DesktopRanch

一款运行在 macOS 屏幕底部的桌面放置游戏：把你的工作区底边变成一条小小的像素牧场。

买小动物、撒食物、摸摸头，看它们长大、攒金币、掉粑粑；清理、喂药、扩建栏位，让牧场一点点热闹起来。牧场常驻屏幕底部，不遮挡工作，空白处点击直接穿透；退出或合上盖子再回来，也会按离线规则结算收益。

本项目为独立创作的原创游戏：玩法、数值、文案与美术均为自主设计与生成，与任何商业游戏无关。

## 功能

- **常驻桌面**：透明置顶条状窗口，只在牧场区域响应鼠标，其余点击穿透；左侧路灯一键收起，菜单栏图标控制显示/隐藏与退出。
- **养动物**：喂食、抚摸、清理便便、生病喂药；吃饱的动物成长更快。
- **产金币**：动物把钱袋攒满，点击收取；钱袋溢出会掉金币，鼠标划过即拾取。
- **买与扩**：明码标价选购不同品质的动物，用金币扩建栏位。
- **设施与装饰**：金钱蜂巢、魔法扫帚等设施自动收币、清扫，牧场长度与水平位置可调。
- **离线结算**：休眠、锁屏、退出期间照常推进，回来后一次性结算。
- **完全离线**：不联网、不收集任何数据，零第三方依赖。

## 系统要求

- macOS 12 Monterey 或更高版本
- 预编译包为 Universal Binary（Apple Silicon / Intel）
- 从源码构建需要 Xcode

## 构建与运行

```bash
# Debug 构建
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Debug build

# 单元测试
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch test

# Release 构建
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Release build
```

也可以直接用 Xcode 打开 `DesktopRanch.xcodeproj` 运行。

启动后没有 Dock 图标（`LSUIElement`），牧场出现在屏幕底部，菜单栏的叶子图标可显示/隐藏牧场或退出。

> 首次打开他人分享的 `.app` 时，因为采用 ad-hoc 签名、未经过公证，需要 右键 → 打开，或执行 `xattr -d com.apple.quarantine DesktopRanch.app`。

## 操作

| 操作 | 效果 |
|---|---|
| 左键点击动物 | 收取钱袋 + 抚摸 |
| 左键点击便便 | 清理 |
| 鼠标划过地面金币 | 拾取 |
| 左键长按拖拽 | 移动动物 |
| 右键点击动物 | 打开牧场面板并选中 |
| 中键点击动物 | 切换跟随 |
| 右侧小屋 | 金币牌、快捷食物、商店/牧场/设置菜单 |
| 左侧路灯 | 收起/展开牧场 |

投喂或用药模式下，左键在牧场撒食物/用药，右键退出该模式。

## 配置与存档

- **数值配置**：[`balance.json5`](DesktopRanch/Resources/Data/balance.json5) 是全部游戏数值的唯一来源，带中文注释与单位，可直接修改后重启生效。配置非法时会报出具体字段，并沿用上一份有效配置。
- **存档位置**：`~/Library/Application Support/DesktopRanch/save.json`，另保留一份 `save.bak.json`；存档为可读 JSON，写入时原子替换。
- **重置存档**：退出游戏后删除上述文件即可（设置面板也提供重置入口，旧档会改名留底）。

## 项目结构

```
DesktopRanch/
├── DesktopRanch/            # App target
│   ├── App/                 # 入口、组合根、GameSession、系统事件
│   ├── Window/              # 透明置顶面板、屏幕布局、菜单栏
│   ├── Render/              # SpriteKit 场景、节点、手势识别
│   ├── UI/                  # AppKit 浮动面板（商店、牧场、设置）
│   ├── Persistence/         # 存档文件 IO
│   └── Resources/           # balance.json5 与图片素材
├── GameCore/                # 纯 Foundation 逻辑 framework
├── GameCoreTests/           # GameCore 单元测试
└── Tools/                   # 素材切帧脚本
```

架构要点：`GameCore` 只依赖 Foundation，不接触渲染、文件系统、系统时间与全局随机数；所有状态变更只经过 `GameCommand → GameEngine.apply`，渲染与 UI 只读状态、只发命令。完整设计见 [ARCHITECTURE.md](ARCHITECTURE.md)，玩法规则见 [GDD.md](GDD.md)。

## 素材

全部图片素材（动物、场景物件、UI 图标）均为 AI 生成后经手工修帧与脚本切帧处理，属于自有素材。逐项来源、生成记录与授权见 [ASSETS_CREDITS.md](ASSETS_CREDITS.md)。

## 贡献

欢迎提交 Issue 与 Pull Request。提交前请确保 `GameCore` 相关改动带有对应单元测试，且 `xcodebuild test` 全部通过。

## 许可证

本项目以 [MIT License](LICENSE) 开源。
