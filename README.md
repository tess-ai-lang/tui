# Tess.Tui

Tess 语言的跨平台 GUI 框架 L2 插件库（`tess_tui`）：以 **AI 友好** 为首要设计目标，
用一份与平台无关的 **统一 UI 语法**（场景描述块）描述界面，再由后端落到 Win32 或 GTK 3。
目标平台：Windows x86-64（`win-x64`）与 Linux x86-64（`posix-x64`）。

- 仓库名：`tui`
- 包名：`tess_tui`
- 插件别名：`tess_tui`
- 产物：`dist/tess.tui.<version>.tlb`
- 根模块：`src/tui/tess.tui.tess`

## 为什么是「AI 友好」

| 设计 | 说明 |
| --- | --- |
| 一份描述、所有平台 | 场景文本与后端无关，换 `win32` / `gtk` 后端不改一行描述 |
| 零歧义语法 | 一行一条指令：`节点 位置参数 key=value`，`{}` 显式块，`#` 注释，缩进无语义 |
| 全量校验 | 未知节点/属性/取值一律 `parse error` 或 `invalid argument`，不猜、不静默忽略 |
| 统一错误 | 所有错误消息 `{kind}: {detail}`，并配 `is_<kind>` 判定函数 |
| 可机读 | `scene_check` 返回节点个数、`scene_find_text` 取文本、`scene_structure_ok` 预检结构 |
| 无回调 | 不要求宿主传函数指针：事件采用「轮询 + 控件状态查询」 |
| 后端可替换 | 纯逻辑层无 `extern`，可 `tessc test` 直接单测；后端签名一致，升级到 macOS/GPU 只需新增后端 |

## 统一 UI 语法

```text
panel main "示例" 480x320 {
  col body pad=12 gap=8 {
    label title "请输入姓名"
    input name placeholder="Your name"
    check agree "同意" checked=true
    button submit "确定"
  }
}
```

- 节点：`panel`（窗口）、`col` / `row`（容器）、`label`、`button`、`input`、`check`、`text`、`space`。
- 位置参数（`position` 从 0 开始）：0 → `name`，1 → `text`，2 → `WxH` 尺寸。
- 属性：`id`（保留，暂不支持）、`text`、`name`、`placeholder`、`value`、`checked`、
  `pad`、`gap`、`width`、`height`、`visible`、`enabled`、`align`。
- 字符串字面量支持 `\"`、`\\`、`\n`、`\t` 转义；`#` 开头的整行为注释。
- 顶层必须以一个 `panel` 开始（`scene_structure_ok` 会校验）。

## 能力清单

| 分组 | 能力 |
| --- | --- |
| 元数据 | `package_name`、`package_version`、`package_platform`、`backend_name`、`is_host_windows`、`backend_available` |
| 能力位 | `capability_bits`（bit0 窗口、bit1 控件、bit2 布局、bit3 事件循环、bit4 绘制）、`supports_windows`、`supports_controls`、`supports_layout`、`supports_loop` |
| 系统度量 | `screen_width`、`screen_height` |
| 错误判定 | `is_error_kind`、`is_invalid_argument`、`is_parse_error`、`is_platform_error`、`is_not_supported`、`is_out_of_memory`、`is_closed`、`is_not_found` |
| 颜色编码 | `colorref`、`clamp_channel`、`utf16_length` |
| 统一 UI 语法 | `node_code`、`node_keyword`、`scene_check`、`scene_count`、`scene_find_text`、`scene_structure_ok`、`scene_verify` |
| 事件循环 | `app_init`、`poke`、`quit_loop` |
| 通知 | `notify` |

## 设计边界与已知限制

- **Win32 后端只提供「不依赖窗口过程」的 API**：Tess 无法把窗口过程（回调）传给
  `RegisterClassExW`，因此 Win32 后端不创建顶层窗口；`scene_verify` 在 win32 上返回
  `not supported: create_window is not implemented by this backend`。
  Win32 后端已绑定系统度量、消息泵、窗口计算/绘制、控件创建与状态读写、对话框 API，
  一旦语言支持回调即可补齐窗口创建。
- **GTK 后端走非回调路线**：不注册 `clicked` / `draw` 等信号回调，事件采用
  `gtk_main_iteration_do(false)` 轮询 + 控件状态查询；`send_message` 以消息语义映射为
  控件状态操作。
- **结构体按内存布局传递**：`WNDCLASSEXW`、`MSG` 等结构由封装层按 `domain.tess` 的布局
  常量在原生内存中手工构造后以 `Int` 地址传入。
- **句柄是不透明 `Int`**：窗口与控件句柄以 `Int` 传递；句柄表（`view::Scene`）只在进程内
  维护，不跨进程、不跨插件导出（`Scene` 结构体不在 FFI 安全类型集合内）。
- **场景语法不含颜色/样式**：颜色通过 `colorref` 生成供宿主自行使用；场景文本只描述
  结构、文本与布局属性。
- **插件 ABI**：经 `plugin::` 导入时所有导出函数返回 `Result<T, Error>`；`&String` 参数
  需先绑定局部变量再取引用（Tess 不允许对字面量取引用）。

## 与参考工程的关系

结构参照 `../win32`（Tess.Win32）与 `../gtk`（Tess.Gtk）的 FFI 包装与双后端模式：

- 纯逻辑层（`domain.tess`）不声明 `extern`，可 `tessc test` 直接单测；
- 平台后端（`win.tess` / `posix.tess`）只依赖纯逻辑层，公开签名完全一致；
- 封装层按职责拆分（`app.tess` / `view.tess`）；
- 根导出层 `tess.tui.tess` 只用 FFI 安全类型，与 `tess.toml` `[lib.exports]` 一一对应。

## 目录结构

```text
tui/
├── VERSION                     # 0.1.0（与 tess.toml [package].version 一致）
├── tess.toml                   # L2 插件清单（[lib.exports] 与根模块 pub fn 一一对应）
├── build.ps1                   # 打包脚本，产出 dist/tess.tui.<version>.tlb
├── README.md
├── CLAUDE.md
├── LICENSE
├── doc/                        # 开发手册与项目规范（既有，不修改）
├── src/tui/
│   ├── tess.tui.tess           # 插件根模块与扁平导出层
│   ├── domain.tess             # 纯逻辑层（错误消息、统一 UI 语法解析、UTF-16、原生内存辅助）
│   ├── app.tess                # 封装层：后端识别、能力位、事件循环、通知
│   ├── view.tess               # 封装层：场景句柄表、控件创建与状态操作
│   ├── win.tess                # Windows 后端（win32）
│   └── posix.tess              # GTK 3 后端（posix 构建时覆盖 win.tess）
├── tests/
│   ├── tui_test_helpers.tess   # 测试辅助（隔离 MIR 限制的取值/比较函数）
│   ├── tui_logic_test.tess     # 纯逻辑层单元测试（tessc test）
│   ├── tui_backend_test.tess   # 封装层 + 后端实测（tessc test）
│   └── tui_plugin_smoke.tess   # 插件导出层冒烟（tessc run）
├── examples/                   # 独立示例工程
├── dist/  output/  libs/       # 构建产物与依赖 .tlb（不纳入 Git）
└── .agents/                    # EAZY.RAG 协作技能（不修改）
```

## 构建

```powershell
# Windows 后端（win-x64），产出 dist/tess.tui.0.1.0.tlb
powershell -File build.ps1

# POSIX 后端（posix-x64），在临时目录用 posix.tess 覆盖 win.tess 后编译
powershell -File build.ps1 -Platform posix
```

参数：`-SourceDir`（默认 `src/tui`）、`-OutputDir`（默认 `dist`）、`-Platform`（`win|posix`，
默认宿主平台）。POSIX 构建在系统临时目录暂存源码并替换后端、平台字面量与 GTK 库名，
`finally` 中清理，不写入仓库。

## 宿主接入

宿主清单声明插件：

```toml
[package]
name = "my_app"
version = "0.1.0"

[build]
plugin-mode = "static"

[plugins.tess_tui]
tlb = "libs/tess.tui.0.1.0.tlb"
```

示例源码：

```tess
import plugin::tess_tui;

fn main() -> Result<Unit, Error> {
    let scene = "panel main \"示例\" 480x320 { ... }";
    let count = tess_tui::scene_check(&scene)?;
    print(format("nodes: {}", count));
    return ok(());
}
```

## 测试与示例

```powershell
tessc fmt --check src/tui tests examples/src
tessc check --diagnostics=json src/tui tests examples/src
tessc test --format=json tests/tui_logic_test.tess
tessc test --format=json tests/tui_backend_test.tess
tessc run tests/tui_plugin_smoke.tess            # 覆盖全部导出，输出 tui plugin smoke: ok
powershell -File build.ps1 -OutputDir examples/libs
powershell -File examples/build.ps1
examples/dist/tess_tui_examples.exe demo         # 输出 tui: ok
```

## 完整导出 API 表

所有导出函数经 `plugin::tess_tui` 导入时返回 `Result<T, Error>`；下表列出根模块签名。

### 元数据

| 函数 | 语义 |
| --- | --- |
| `package_name() -> String` | 包标识 `tess.tui` |
| `package_version() -> String` | 包版本（与 `VERSION` 一致） |
| `package_platform() -> String` | 目标平台（`win-x64` / `posix-x64`） |
| `backend_name() -> String` | 当前后端标签（`win32` / `gtk`） |
| `is_host_windows() -> Bool` | 当前后端是否承载于 Windows 宿主机 |
| `backend_available() -> Bool` | 当前后端是否可用 |
| `capability_bits() -> Int` | 能力位（bit0 窗口、bit1 控件、bit2 布局、bit3 事件循环、bit4 绘制） |
| `supports_windows() -> Bool` | 是否支持窗口能力 |
| `supports_controls() -> Bool` | 是否支持控件能力 |
| `supports_layout() -> Bool` | 是否支持布局容器能力 |
| `supports_loop() -> Bool` | 是否支持事件循环能力 |
| `screen_width() -> Int` | 主屏宽度（像素） |
| `screen_height() -> Int` | 主屏高度（像素） |

### 错误判定

| 函数 | 语义 |
| --- | --- |
| `is_error_kind(message: &String, kind: &String) -> Bool` | 消息是否带 `{kind}: ` 前缀 |
| `is_invalid_argument(message: &String) -> Bool` | 是否参数非法 |
| `is_parse_error(message: &String) -> Bool` | 是否场景语法错误 |
| `is_platform_error(message: &String) -> Bool` | 是否平台调用失败 |
| `is_not_supported(message: &String) -> Bool` | 是否后端不支持 |
| `is_out_of_memory(message: &String) -> Bool` | 是否内存分配失败 |
| `is_closed(message: &String) -> Bool` | 是否句柄失效 |
| `is_not_found(message: &String) -> Bool` | 是否未找到 |

### 颜色与编码

| 函数 | 语义 |
| --- | --- |
| `colorref(red: Int, green: Int, blue: Int) -> Int` | 构造 Win32 COLORREF（0x00BBGGRR） |
| `clamp_channel(value: Int) -> Int` | 通道值裁剪到 0..255 |
| `utf16_length(text: &String) -> Int` | UTF-16 码元个数（不含 NUL） |

### 统一 UI 语法

| 函数 | 语义 |
| --- | --- |
| `node_code(keyword: &String) -> Int` | 节点关键字 → 节点代码（未知返回 0） |
| `node_keyword(code: Int) -> String` | 节点代码 → 关键字（未知返回空串） |
| `scene_check(text: &String) -> Result<Int, Error>` | 校验场景文本，返回节点个数或 `parse error` |
| `scene_count(text: &String, keyword: &String) -> Result<Int, Error>` | 统计某类节点出现次数 |
| `scene_find_text(text: &String, name: &String) -> Result<String, Error>` | 取指定名字节点的文本 |
| `scene_structure_ok(text: &String) -> Result<Int, Error>` | 结构预检（顶层必须是 `panel`），返回节点个数 |
| `scene_verify(text: &String) -> Result<Int, Error>` | 实际挂载到后端并销毁，返回创建的控件个数 |

### 事件循环与通知

| 函数 | 语义 |
| --- | --- |
| `app_init() -> Result<Unit, Error>` | 初始化后端（GTK 执行 `gtk_init_check`） |
| `poke(blocking: Bool, timeout_ms: Int) -> Bool` | 推进一轮事件循环；`timeout_ms < 0` 表示阻塞等待，`0` 立即返回，`> 0` 最多等待该毫秒数 |
| `quit_loop() -> Unit` | 请求退出事件循环 |
| `notify(title: &String, text: &String) -> Result<Int, Error>` | 弹出系统消息提示，返回响应码；空标题报 `invalid argument`，win32 后端报 `not supported` |

## 平台说明

- **win32 后端**：`win.tess` 绑定 `user32.dll` / `gdi32.dll` / `kernel32.dll`（`LoadCursorW`、
  `GetSystemMetrics`、`PeekMessageW`、`MessageBoxW`、GDI 绘制等）。不创建窗口（无窗口过程）。
- **gtk 后端**：`posix.tess` 绑定 GTK 3（Windows 用 `libgtk-3-0.dll` 等，POSIX 构建时替换为
  `libgtk-3.so.0` 等）。支持窗口、容器、控件、消息对话框与事件循环迭代。
- 两后端公开签名与语义完全一致；差异通过 `backend_name()` / `capability_bits()` 暴露。

## 平台与语义约定

- 错误消息统一 `{kind}: {detail}`，与 `is_<kind>` 判定函数一致。
- `timeout_ms` 约定：`< 0` 阻塞等待，`0` 立即返回，`> 0` 最多等待该毫秒数。
- `scene_check` 成功返回节点个数；`scene_verify` 在不能创建窗口的后端返回 `not supported`。
