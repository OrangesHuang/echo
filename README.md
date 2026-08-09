# Echo

> Qoder CLI 的灵动岛可视化伴侣

Echo 是一款 macOS 菜单栏常驻应用，将 Qoder CLI 的 Hook 事件流实时渲染到 MacBook 刘海周围。

![Echo Icon](Sources/Echo/Resources/AppIcon.icns)

## 功能

- **U 形光环** — 围绕刘海的呼吸灯，颜色随会话状态变化：
  -  绿色呼吸：有活跃会话
  - 🟡 黄色静态：空闲
  - 🔴 红色呼吸：工具执行失败（10s）
  -  紫色呼吸：Plan 模式等待批准
  - 💛 黄色闪烁：30s 无事件，提醒回来看
- **会话面板** — 鼠标悬停刘海时展开黑色药丸面板，展示：
  - 项目名、来源徽标、模型徽标
  - 当前运行工具 + 输入预览 + 已运行时长
  - 工具计数、子 Agent 数、最近错误
  - 最近用户 prompt
- **零侵入** — 独立转发器进程，UDS 单向 fire-and-forget，任何失败静默退出，绝不拖慢 CLI

## 架构

```
Qoder CLI ──hook──▶ echo-notify ──UDS──▶ Echo.app ──▶ 灵动岛光环
```

| 组件 | 说明 |
|---|---|
| `echo-notify` | 独立转发器，stdin 收 JSON → 归一化 → 4 字节长度前缀帧 → UDS 发送 |
| `HookBroker` | UDS 监听端，`DispatchSourceRead` 非阻塞 accept，解码后 dispatch 到主线程 |
| `SessionStore` | 会话状态机，1Hz 心跳驱动 UI 计时器，自动回收僵死会话/工具 |
| `DynamicIslandView` | SwiftUI 根视图，光环优先级：失败 > Plan > 活跃/空闲 + idle 闪烁叠加层 |
| `ToolHookManager` | 幂等写入 `~/.qoder-cn/settings.json`，生成 wrapper 脚本，退出自动卸载 |

## 安装

### 从源码构建

```bash
# 依赖：macOS 13+, Xcode Command Line Tools, Swift 5.9+
swift build -c release
./build_dmg.sh
```

产物：`build/Echo.app` 和 `build/Echo.dmg`

### 手动运行（开发模式）

```bash
swift build
.build/debug/Echo
```

菜单栏会出现 `circle.dashed` 图标，点击可开启灵动岛光环。

## 配置

### 开启/关闭

- 菜单栏 → 勾选「Dynamic Island Halo」
- 或设置面板（⌘,）→ General → Enable Dynamic Island Halo

### 多屏支持

设置面板 → Display → 选择目标显示器（默认跟随主屏）

### Hook 注册

Echo 启动时自动将 12 个事件注册到 `~/.qoder-cn/settings.json`：

```
SessionStart, SessionEnd, UserPromptSubmit,
PreToolUse, PostToolUse, PostToolUseFailure,
Stop, StopFailure, SubagentStart, SubagentStop,
PreCompact, CwdChanged
```

退出时自动卸载，恢复干净的配置文件。

## 验证

### 不启动 CLI 的端到端测试

```bash
# 1. 启动 Echo（debug 或 release 均可）
.build/debug/Echo

# 2. 运行模拟脚本（另一个终端）
python3 simulate_plan.py
```

模拟脚本会依次发送 SessionStart → 工具调用 → EnterPlanMode → ExitPlanMode → Stop，观察光环颜色变化：绿 → 紫 → 紫 awaiting → 绿 → 黄。

### 检查 Hook 是否注册

```bash
jq '.hooks | keys' ~/.qoder-cn/settings.json
```

### 查看原始事件日志

```bash
tail -f /tmp/echo/hook-events.jsonl
```

### 检查 Socket

```bash
ls -la /tmp/echo/hook.sock
```

## 工程结构

```
echo/
├── Package.swift
├── Info.plist
├── build_dmg.sh
├── simulate_plan.py
├── TECHNICAL_INTERNALS.md
── Sources/
    ├── HookProtocol/          # 共享协议（两端共用）
    │   └── HookProtocol.swift
    ├── echo-notify/           # 转发器
    │   └── main.swift
    └── Echo/                  # 主 App
        ├── App/               # 入口、AppDelegate、设置面板
        ├── Hooks/             # HookBroker + ToolHookManager
        ├── DynamicIsland/
        │   ├── Store/         # Session, SessionStore, ToolExecution
        │   ├── View/          # 光环 + Pill 面板
        │   └── *.swift        # 窗口、控制器、几何、偏好
        └── Resources/
            └── AppIcon.icns
```

## 常量参考

| 常量 | 值 |
|---|---|
| Socket 路径 | `/tmp/echo/hook.sock` |
| 日志路径 | `/tmp/echo/hook-events.jsonl` |
| Hook 配置 | `~/.qoder-cn/settings.json` |
| Wrapper 目录 | `~/.echo/hooks/` |
| 帧上限 | 4 MiB |
| 心跳 | 1 Hz |
| Idle 闪烁阈值 | 30s |
| 工具僵死窗口 | 30s |
| 会话僵死窗口 | 300s |
| 失败光环持续时间 | 10s |
| 动画帧率 | 30fps |
| 会话上限 | 6 |

## 扩展

### 新增终端工具

在 `ToolHookManager.tools` 中添加 `TerminalTool`：

```swift
TerminalTool(id: "mycli",
             displayName: "My CLI",
             settingsPath: "~/.mycli/settings.json",
             enabledDefaultsKey: "Echo.hook.mycli.enabled")
```

wrapper 生成、识别、卸载全部自动适配。

### 新增事件

1. `notifyEvents` 加事件名
2. `HookNotificationType` 加 case
3. `echo-notify` switch 加映射
4. `SessionStore.ingest` 加处理
5. 按需加光环/徽标

## 已知限制

- 会话上限硬编码 6，超出不可滚动
- 行高 82pt 是热区与布局之间的手工约定，改卡片内容需同步
- Pill 目前纯展示，无点击行为（`transcriptPath` 已采集，可扩展）
- `readExactly` 未做 short-read 循环（UDS 本地小帧下几乎总成立）
- 多屏下窗口只存在于单一目标屏幕

## License

MIT
