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
  `pad`、`gap`、`width`、`height`、`visible`、`enabled`、`align`，
  以及美化样式相关的 `theme`、`style`、`font`、`color`、`back`（见下节）；
  窗体级的 `resizable`（固定尺寸）与控件级的 `action`（点击动作模板）。
- 字符串字面量支持 `\"`、`\\`、`\n`、`\t` 转义；`#` 开头的整行为注释。
- 顶层必须以一个 `panel` 开始（`scene_structure_ok` 会校验）。

## 标准美化界面样式（主题令牌）

框架自带一套与平台无关的**标准美化样式**，由纯逻辑层 `src/tui/theme.tess` 的
**设计令牌（Design Token）**集中定义；场景里不写任何样式属性时也会自动套用，
因此「写个 `panel` 就有像样的窗体」。

### 内置主题

| 主题 | 令牌 | 说明 |
| --- | --- | --- |
| `light`（默认） | 中性灰底 + 蓝色强调色 | 长时间阅读的办公界面；`panel` 不写 `theme=` 即用它 |
| `dark` | 低亮度底 + 高对比文字 | 全屏 / 夜间场景；`panel ... theme=dark { ... }` 切换 |

主题令牌是一份**稳定的公开契约**（`theme_color(主题名, 令牌名) -> COLORREF` 可查询）：

| 令牌 | 含义 | light（RGB） | dark（RGB） |
| --- | --- | --- | --- |
| `text` | 正文文字 | 28,32,38 | 232,236,241 |
| `muted` | 次要文字 | 108,118,130 | 150,160,172 |
| `surface` | 窗体底色 | 246,247,249 | 30,33,39 |
| `border` | 描边 | 214,219,226 | 60,66,76 |
| `accent` | 主强调色 | 31,106,214 | 76,141,240 |
| `accent_text` | 强调色上的文字 | 255,255,255 | 16,18,22 |
| `danger` | 危险色 | 197,48,48 | 226,84,84 |
| `danger_text` | 危险色上的文字 | 255,255,255 | 16,18,22 |

间距与尺寸令牌（同样在 `theme.tess`）：`pad=16`、`gap=12`、`window_pad=16`、
`font_size=14`、`font_title=18`、`window_width=900`、`window_height=600`、
`control_height=30`、`label_height=22`、`button_width=120`、`input_width=280`、`radius=6`。

### 默认窗体尺寸

**`panel` 不写尺寸时，窗体用主题的默认尺寸 `900x600`（逻辑像素）并居中显示**。
`panel ... 960x640` 之类的显式尺寸仍然优先；`theme=dark` 也带同样的默认尺寸。

### 四边相同的内容边距（win32 布局）

**`panel` 声明的尺寸是客户区尺寸**（`window_set_default_size` 在 Win32 上把外框放大
边框 + 标题栏的额外宽高，与 GTK 的 `gtk_window_set_default_size` 语义一致）；布局一律取
**实测客户区**（`window_get_width` / `window_get_height`），取不到时才回退声明值。

win32 后端的布局是**两趟**（`view::layout_pass`）：

1. **量**——先只算坐标不摆放，得到整块内容的包围盒（`layout_pass(..., phase = 0, ...)`，起点 `0`）；
2. **摆**——按**四边统一边距**重排并 `widget_place` 下发（`phase = 1`，起点即该边距）。

统一边距由 `view::uniform_margin` 给出：先扣掉容器 `pad`（四边内边距）占的
`2 * pad`，再取两轴余量的较小值
`m = min((客户区宽 - 2 * pad - 内容宽) / 2, (客户区高 - 2 * pad - 内容高) / 2)`；
内容超出客户区时收敛为 `0`。容器 `col` 的 `pad` 只在派生子层时加一次，于是
**左右留白恒相等且等于 `pad + m`**（`view::scene_margin()` / `view::scene_container_pad()`
可查询挂载结果）。
例：`480x200` 客户区里的「三行元素」内容 `432x110`、`col body pad=16`：
横向 `(480-32-432)/2 = 8`、纵向 `(200-32-110)/2 = 29` → 取 `m = 8` →
左右、上留白各 `pad + m = 24`，内容 `x = 24`、右留白 `480 - (24 + 432) = 24`。

gtk 后端由 `GtkBox` 自行排布（`widget_place` 为空实现），不受本规则影响。

```text
panel main "示例" {        # 不写尺寸 → 900x600，light 主题
  col body pad=16 gap=12 {
    label title "标题" style=title
    input name placeholder="Your name"
    button submit "确定" style=primary
  }
}
```

### 窗体：纯白底 / 固定尺寸 / 点击动作

```text
panel main "示例" 480x200 back=#FFFFFF resizable=false {
  col body pad=16 gap=12 {
    label ask "请输入你的名字："
    input name width=432 height=32
    button confirm "确认" action="你好， {name}！"
  }
}
```

`back=#FFFFFF` 把窗体底色换成纯白（`surface` 令牌一并替换，标签底色随之变白）；
`resizable=false` 固定尺寸、去掉最大化；`action=` 是点击动作模板（`{控件名}` 取该控件
当前文本），点击【确认】后弹出「你好， {输入框内容}！」。

### 受控样式名（`style=`）

| 样式 | 适用节点 | 效果 |
| --- | --- | --- |
| `default` | 全部 | 主题的节点默认样式（高度 / 宽度 / 内边距 / 字色） |
| `title` | `label` | 字号取 `font_title`、加粗、行高 +8 |
| `muted` | `label` / `text` | 文字色取 `muted` 令牌 |
| `primary` | `button` | 实心强调色块（底色 `accent` + 字色 `accent_text`） |
| `danger` | `button` | 实心危险色块（底色 `danger` + 字色 `danger_text`） |

样式名是**有限集合**：未知样式 / 未知主题 / 非法颜色一律 `parse error`（不猜、不静默忽略）。

### 控件默认背景（透明 → 窗体背景色）

标准样式下**文本类控件（`text`）与选框控件（`check`）默认背景透明**：不写任何属性时
它们就叠在窗体底色上，不会出现白色/灰色的色块。语义由 `theme::node_style_background`
（`0` 透明 / `1` 与窗体一致 / `2` 填充）表述，实际下发的 COLORREF 由
`theme::node_style_back_color` 结合主题解析：

| 节点 | 默认背景 | 说明 |
| --- | --- | --- |
| `text` | **透明** | 后端不支持透明时回退窗体背景色 |
| `check` | **透明** | 同上 |
| `panel` | 与窗体一致（`surface`） | 窗体客户区底色 |
| `label` / `col` / `row` / `space` / `input` | 与窗体一致（`surface`） | 不透明，取窗体底色 |
| `button`（`default`） | 控件原生外观 | 不覆盖背景 |
| `button`（`primary` / `danger`） | 实心强调色块 | 填充 `accent` / `danger` |

双后端落地差异（**无法透明就与窗体背景色一致**）：

- **gtk**：标签与复选框本身透明绘制，`widget_set_colors` 收到 `background = 0` 时**不下发**
  任何背景，控件自然透出窗体底色；
- **win32**：标准控件无法真正透明，`widget_set_colors` 在收到 `background = 0` 时把
  STATIC（`label` / `space`）与 EDIT（`input` / `text`）的背景刷成**窗体背景色**
  （`widget_set_colors` → `window_background`：从控件向上找到顶层窗体，取其
  `WM_GETBKCOLOR`，未设时回退主题 `light` 的 `surface`）；BUTTON（`button` / `check`）
  由系统主题绘制，`WM_SETBKCOLOR` 不生效，保持控件原生外观；
- win32 窗体客户区画刷在窗口类注册时由 `surface_brush()` 固定为主题 `surface`，因此
  「窗体背景色」与控件回退的底色同源；`panel theme=dark` 时窗体画刷仍为 `light` 的
  `surface`（窗口类已注册，无法更换），该主题差异作为已知限制。

`node_style_name(kind, theme)` 的摘要末尾会给出 `back=` 取值：`transparent`（透明）或
`#RRGGBB`（实际下发的背景色）。

### 新增的样式属性

| 属性 | 取值 | 说明 |
| --- | --- | --- |
| `theme=` | `light` \| `dark` | 仅 `panel`；选择内置主题，默认 `light` |
| `style=` | `default` \| `title` \| `muted` \| `primary` \| `danger` | 受控样式名（见上表） |
| `font=` | `>= 0` 的整数 | 字号覆盖，0 表示用主题默认 |
| `color=` | `#RRGGBB` 或 `#RGB` | 文字色覆盖（只接十六进制，颜色名如 `red` 报 `parse error`） |
| `back=` | `#RRGGBB` 或 `#RGB` | 背景色覆盖；`panel back=#FFFFFF` 即**纯白窗体**（`surface` 令牌随之替换，`label` 等「与窗体一致」的底色一起变白） |
| `resizable=` | `true` \| `false` | 仅 `panel`；`false` = **固定尺寸**（去掉 `WS_THICKFRAME`/`WS_MAXIMIZEBOX`，系统菜单移除「最大化」「大小」），默认 `true` |
| `action=` | 任意文本（支持 `{控件名}` 占位） | 点击该控件时弹出模态消息；`{控件名}` 展开为该控件的当前文本 |

节点显式属性优先于主题：例如 `label title "标题" style=title font=20 color=#1E90FF`。

`action=` 是**点击动作模板**：事件循环（`scene_run` / `view::run_until_closed`）每泵一轮消息就
询问后端「刚才有按钮被点击吗」，取到后把模板里的 `{控件名}` 换成对应控件的当前文本，再弹出
模态消息框（win32 `MessageBoxW`、gtk `gtk_message_dialog_new`）。例：

```text
panel main "示例" 480x200 back=#FFFFFF resizable=false {
  col body pad=16 gap=12 {
    label ask "请输入你的名字："
    input name width=432 height=32
    button confirm "确认" action="你好， {name}！"
  }
}
```

在输入框里填 `小明` 后点【确认】，弹出「你好， 小明！」。

### 双后端如何落地

- **win32**：`CreateFontW` + `WM_SETFONT` 设字号（中文用 Microsoft YaHei，粗体 `weight=700`），
  `WM_SETTEXTCOLOR` / `WM_SETBKCOLOR` 设前景/背景色（`background = 0` 的透明控件回退为
  窗体背景色，见上节），窗口类画刷用 `surface` 令牌的实心刷，`window_center` 用
  `GetSystemMetrics` 与 `GetWindowRect` 把窗体居中；
- **gtk**：`pango_font_description_from_string` + `gtk_widget_override_font` 设字号，
  `gtk_widget_override_color` / `gtk_widget_override_background_color` 设配色，
  `gtk_window_set_position(1)` 居中；
- 两端新增的公开函数签名完全一致：`window_set_theme`、`window_center`、`widget_set_font`、
  `widget_set_colors`、`window_set_resizable`、`window_draw_text`、`take_click`，因此
  `build.ps1 -Platform posix` 可同源码编译。

### 窗体底色、固定尺寸与标签绘制（win32 落地细节）

- **窗体底色**：`window_set_theme` 除了把主题 `surface` 记到窗体对象上供子控件回退，
  还用 `SetClassLongPtrW(GCLP_HBRBACKGROUND)` 把窗口类画刷替换为该颜色的实心刷，因此
  `panel back=#FFFFFF` 的窗体客户区就是纯白；
- **固定尺寸**：`window_set_resizable(false)` 去掉 `WS_THICKFRAME`/`WS_MAXIMIZEBOX` 并从系统
  菜单删除「最大化」「大小」项（gtk 侧是 `gtk_window_set_resizable`）；
- **标签绘制**：Win32 的 `STATIC` 只认 `WM_CTLCOLORSTATIC` 返回的系统灰刷（`COLOR_BTNFACE`），
  `WM_SETBKCOLOR` 对它无效，而 Tess 不能注册窗口过程去回答该消息。因此 win32 后端把
  `label` 建为**无边框只读 EDIT** 并由封装层在 `show` 后用 `GetDC` + `TextOutW` 在窗体 DC
  上自绘（`view::paint_labels` / `backend::window_draw_text`），这样「与窗体底色一致」的标签
  真正是纯白底、且文字正常显示；gtk 的 `GtkLabel` 自带透明绘制，`window_draw_text` 为空实现；
- **点击事件**：Tess 不能注册窗口过程，按钮的 `WM_COMMAND` 又由 `SendMessage` 直接送达父窗口
  （不进消息队列），因此 win32 后端在消息泵里旁听**队列中的鼠标消息**（`WM_LBUTTONUP`，
  `msg.hwnd` 即被点子控件）与 `WM_COMMAND`/`BN_CLICKED`，把被点击控件记到挂在窗体上的
  「点击登记表」（`SetPropW`），由 `take_click` 取走；gtk 后端按既有「无回调路线」恒返回 0。

已知限制：Win32 的 BUTTON 控件（`button` / `check`）由系统主题绘制，`WM_SETBKCOLOR` 不生效，
保持控件原生外观；`panel theme=dark` 的窗体画刷仍为 `light` 的 `surface`（窗口类注册后无法
更换，但 `panel back=` 会换）；字体句柄交由系统在进程退出时回收；**DPI 感知未处理**，
`900x600` 等尺寸按物理像素直接使用；win32 的标签自绘在下一次 `show`/`scene_run` 时重绘，
被窗口遮挡后再露出可能丢失文字（消息循环每轮不重绘）。

## 能力清单

| 分组 | 能力 |
| --- | --- |
| 元数据 | `package_name`、`package_version`、`package_platform`、`backend_name`、`is_host_windows`、`backend_available` |
| 能力位 | `capability_bits`（bit0 窗口、bit1 控件、bit2 布局、bit3 事件循环、bit4 绘制）、`supports_windows`、`supports_controls`、`supports_layout`、`supports_loop` |
| 系统度量 | `screen_width`、`screen_height` |
| 错误判定 | `is_error_kind`、`is_invalid_argument`、`is_parse_error`、`is_platform_error`、`is_not_supported`、`is_out_of_memory`、`is_closed`、`is_not_found` |
| 颜色编码 | `colorref`、`clamp_channel`、`utf16_length` |
| 标准美化样式 | `theme_names`、`theme_color`、`theme_window_width`、`theme_window_height`、`node_style_name` |
| 统一 UI 语法 | `node_code`、`node_keyword`、`scene_check`、`scene_count`、`scene_find_text`、`scene_structure_ok`、`scene_verify`、`scene_run` |
| 事件循环 | `app_init`、`poke`、`quit_loop` |
| 通知 | `notify` |

## 设计边界与已知限制

- **Win32 后端的窗口走「系统默认窗口过程」**：Tess 无法把窗口过程（回调）传给
  `RegisterClassExW`，因此窗口类一律注册系统默认窗口过程 `DefWindowProcW`（经运行时
  `GetProcAddress` 取得函数地址），消息由宿主消息循环 `PeekMessageW` → `TranslateMessage`
  → `DispatchMessageW` 翻译并分发。顶层窗体用 `CreateWindowExW` 创建，标签 / 按钮 /
  输入框 / 复选框 / 多行文本分别是 `STATIC` / `BUTTON` / `EDIT` 标准控件子窗口，文本与
  选中状态由控件自身消息处理。Win32 没有盒子控件，容器即父窗口本身，控件位置由封装层
  `layout_pass` 按节点次序显式给出（`backend::widget_place` → `MoveWindow`）。
- **Win32 无法传回调，因此不含自绘绘制位**：Win32 的能力位为 `15`（窗口 + 控件 + 布局
  + 事件循环），没有 bit4 绘制；GTK 为 `31`。宿主应按能力位而非平台名判断可用 API。
- **GTK 后端走非回调路线**：不注册 `clicked` / `draw` 等信号回调，事件采用
  `gtk_main_iteration_do(false)` 轮询 + 控件状态查询；`send_message` 以消息语义映射为
  控件状态操作。
- **结构体按内存布局传递**：`WNDCLASSEXW`、`MSG` 等结构由封装层按 `domain.tess` 的布局
  常量在原生内存中手工构造后以 `Int` 地址传入。
- **句柄是不透明 `Int`**：窗口与控件句柄以 `Int` 传递；句柄表（`view::Scene`）只在进程内
  维护，不跨进程、不跨插件导出（`Scene` 结构体不在 FFI 安全类型集合内）。
- **场景语法不含颜色/样式**：颜色通过 `colorref` 生成供宿主自行使用；场景文本只描述
  结构、文本与布局属性。**（已被「标准美化界面样式」取代：现在支持 `theme=` / `style=` /
  `font=` / `color=` 四个受控属性，默认样式由 `theme.tess` 的主题令牌给出。）**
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
│   ├── theme.tess              # 纯逻辑层：主题设计令牌与节点默认样式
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

示例源码（纯 GUI 程序：双击即显示窗体，无命令行子命令、无控制台窗口）：

```tess
import plugin::tess_tui;

fn main() -> Result<Unit, Error> {
    tess_tui::app_init()?;
    let scene = "panel main \"示例\" { ... }";   // 不写尺寸 → 主题默认 900x600
    let mounted = tess_tui::scene_run(&scene)?;   // 挂载 → 显示 → 事件循环运行到窗体关闭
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
examples/dist/tess_tui_examples.exe              # 双击等价：显示示例窗体（GUI 子系统，无控制台）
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
| `scene_run(text: &String) -> Result<Int, Error>` | 挂载为真实窗体并显示，阻塞在事件循环里直到窗体被关闭，返回创建的控件个数 |

### 标准美化样式（主题令牌）

| 函数 | 语义 |
| --- | --- |
| `theme_names() -> String` | 内置主题名（逗号分隔：`light,dark`） |
| `theme_color(name: &String, token: &String) -> Int` | 主题令牌 → COLORREF；未知主题回退 `light`，未知令牌返回 0 |
| `theme_window_width(name: &String) -> Int` | 主题默认窗体宽度（逻辑像素，900） |
| `theme_window_height(name: &String) -> Int` | 主题默认窗体高度（逻辑像素，600） |
| `node_style_name(kind: &String, theme: &String) -> String` | 节点默认样式摘要（`kind=...;width=...;height=...;pad=...;gap=...;font=...;text=#RRGGBB;back=transparent|#RRGGBB`） |

### 事件循环与通知

| 函数 | 语义 |
| --- | --- |
| `app_init() -> Result<Unit, Error>` | 初始化后端（GTK 执行 `gtk_init_check`） |
| `poke(blocking: Bool, timeout_ms: Int) -> Bool` | 推进一轮事件循环；`timeout_ms < 0` 表示阻塞等待，`0` 立即返回，`> 0` 最多等待该毫秒数 |
| `quit_loop() -> Unit` | 请求退出事件循环 |
| `notify(title: &String, text: &String) -> Result<Int, Error>` | 弹出系统消息提示，返回响应码；空标题报 `invalid argument`，win32 后端报 `not supported` |

## 平台说明

- **win32 后端**：`win.tess` 绑定 `user32.dll` / `gdi32.dll` / `kernel32.dll`（`RegisterClassExW` +
  `DefWindowProcW`、`CreateWindowExW`、`ShowWindow`、`MoveWindow`、`GetClientRect`、
  `PeekMessageW`、`MessageBoxW`、GDI 绘制等）。创建真实顶层窗体与标准控件子窗口。
- **gtk 后端**：`posix.tess` 绑定 GTK 3（Windows 用 `libgtk-3-0.dll` 等，POSIX 构建时替换为
  `libgtk-3.so.0` 等）。支持窗口、容器、控件、消息对话框与事件循环迭代。
- 两后端公开签名与语义完全一致；差异通过 `backend_name()` / `capability_bits()` 暴露。

## 平台与语义约定

- 错误消息统一 `{kind}: {detail}`，与 `is_<kind>` 判定函数一致。
- `timeout_ms` 约定：`< 0` 阻塞等待，`0` 立即返回，`> 0` 最多等待该毫秒数。
- `scene_check` 成功返回节点个数；`scene_verify` 两个后端都会真实创建控件树（返回控件个数并立即销毁）；
  `scene_run` 挂载为真实窗体并阻塞在事件循环里直到窗体被关闭。
