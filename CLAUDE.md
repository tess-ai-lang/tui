# CLAUDE.md — Tess.Tui

> GUI frame for the Tess language（EAZY.RAG 项目 ID: 26）

## Project overview

Tess.Tui 是 Tess 语言的跨平台 GUI 框架仓库，按《Tess 项目规范》以 Tess L2 插件
（`.tlb` 专用库）形式交付，目标平台为 Windows x86-64 与 Linux x86-64。
设计首要目标是 **AI 友好**：一份与平台无关的 **统一 UI 语法**（场景描述块），
由 `win32` / `gtk` 两种后端落地，未来可新增 macOS 与 GPU 自绘后端而不改描述。

## Reference documentation

- `doc/Tess开发手册-v0.6.23.md` — 语言语法、类型系统、标准库、tessc 工具链、插件/FFI/诊断。
- `doc/Tess项目规范.md` — 仓库布局、分层、命名、tess.toml、build.ps1、测试、示例、文档与 Git 规范。

## Current state

- 工具链：本机 `tessc 0.6.25.0 (M0-M17 toolchain)`。
- 源码（`src/tui/`）：
  - `tess.tui.tess` — 根模块与扁平导出层（41 个 `pub fn`，与 `[lib.exports]` 一一对应）。
  - `domain.tess` — 纯逻辑层（错误消息与判定、统一 UI 语法解析、UTF-8↔UTF-16、原生内存辅助、布局常量、受控主题/样式名与 `parse_color`）。
  - `theme.tess` — 纯逻辑层：标准美化样式的**主题设计令牌**（light/dark）、令牌→COLORREF、每类节点的默认样式表（`node_style`）与受控样式名。
  - `app.tess` — 封装层：后端识别、能力位、事件循环推进、系统通知。
  - `view.tess` — 封装层：场景句柄表（`Scene` / `Entry`）、控件创建、状态操作、挂载；按主题下发字号/配色/默认尺寸，`layout_pass` 的间距与控件尺寸取自主题令牌。
  - `win.tess` — Windows 后端（`win32`：系统默认窗口过程 `DefWindowProcW` + `CreateWindowExW`
    真实创建顶层窗体与 `STATIC`/`BUTTON`/`EDIT` 标准控件子窗口）。
  - `posix.tess` — GTK 3 后端（`gtk`，`posix` 构建时覆盖 `win.tess` 并替换库名与平台字面量）。
- 测试：`tests/tui_logic_test.tess`（25 例）、`tests/tui_backend_test.tess`（9 例）、
  `tests/tui_plugin_smoke.tess`（导出层冒烟）、`tests/tui_test_helpers.tess`（辅助）。
- 示例：`examples/`（`tess_tui_examples`，**纯 GUI 程序**：双击显示窗体，无子命令、无控制台；
  Windows 构建产物 PE 子系统改写为 `2`（`IMAGE_SUBSYSTEM_WINDOWS_GUI`））。
- 验证程度：`tessc fmt --check` / `check` / `test`（23 例全过）/ `build.ps1`（win 与 posix）/
  插件冒烟 / 示例（双击启动 → 显示窗体 → `WM_CLOSE` 关闭 → 退出码 0）均已通过。

## Important constraints

1. **语言硬规则**：语句必须 `;` 结尾；条件必须加括号；必须显式 `return` 与显式函数签名；
   无隐式转换/重载/宏/三元/链式比较/truthiness/null/异常（用 `Option` 与 `Result`）；
   `where` 是保留字；用 `format(...)` 而非 `format!`；`ok` / `err` / `some` / `none` 是构造器，
   不能作变量名。
2. **FFI 边界**：`extern [ "库名" ] fn name(...) -> Ret;` 无函数体；参数仅 `Int`/`Float64`，
   返回仅 `Int`/`Float64`/`Unit`；只能在 `unsafe { ... }` 内调用 → GUI 句柄以 `Int` 传递。
3. **插件导出层**只用 FFI 安全类型；`&String` 参数先复制为本地值；参数名不得与函数名相同；
   `pub fn` 集合与 `[lib.exports]` 一一对应；经 `plugin::` 导入时所有导出返回 `Result<T, Error>`。
4. **模块与依赖**：一文件一模块，跨文件必须 `import "x.tess" as x;`（相对路径、`/` 分隔）；
   分层单向无环：纯逻辑层 ← 封装层 ← 根导出层；平台后端只依赖纯逻辑层。
5. **MIR 0.6.25 已知限制（踩坑记录）**：
   - **没有全局可变变量**：跨调用状态只能放原生内存并经指针传递；Win32 后端的窗口/控件
     状态全由 Win32 对象自身承载（父子关系在 `CreateWindowExW` 的 `hwndParent` 上确定），
     布局状态由封装层 `view::layout_pass` 用局部数组按层级游标计算后显式下发。
   - **数组下标不能赋值**（`xs[i] = v` 报 E4008）：要更新数组元素须重建数组并返回。
   - **不要对字面量取引用**：`fn f(x: &String)` 调用时必须先 `let s = "..."; f(&s);`。
   - **不要在单函数内多次跨插件调用 + 局部复用**：会触发 E4008；把每项断言拆成独立小函数。
   - **`GetProcAddress` 的符号名必须是单字节（ANSI）**：传宽字符串会返回 0（无错误码），
     `DefWindowProcW` 的函数地址因此取不到。
   - **`match (r) { case err(e) => ... }` 里直接取 `e.message` 做参数**可能报
     `unknown struct Error`；先 `let message = fault.message;` 再传。
   - **跨模块 `pub const` 直接比较**可能得到错误结果 → 用本仓库 `tests/tui_test_helpers.tess`
     的小函数（`same` / `same_text`）隔离比较。
   - **`&var` 深传**：把 `&var T` 再传给下一层函数（`&var` 链）时，改动可能不落到调用方的
     结构体上 → 本仓库解析器统一用 **值传递 + 返回新结构**（`apply_position(node: UiNode, ...)
     -> Result<UiNode, Error>`）。
   - **字面量借用**：`&"x"` 非法（见上）；`&var` 引用参数不能用于原始类型（`&var Int`）。
6. **工具链坑**：`tessc build`/`run` 只接受单个文件，`check`/`test`/`fmt`/`doc` 接受目录；
   `tessc check` 遇清单引用尚未生成的 `.tlb` 报 E9007（先构建或使用暂存清单）；
   POSIX 侧 `memset` 是 `unsafe` 内建，不可再 `extern fn memset`。
7. **构建脚本**：幂等、每步回显原始命令、失败即 `throw`；POSIX 后端在系统临时目录暂存
   （`finally` 清理），不得写入仓库；写文件统一 UTF-8 无 BOM。
8. **Git 纪律**：不自行开分支、不自动提交/推送；`.mcp.json`、`.orbit/`、`dist/`、`output/`、
   `*.exe`、`examples/libs/*.tlb` 不提交；不改动 `doc/` 历史文档与 `.agents/skills/eazy-rag-*`。
9. **协作工具**：EAZY.RAG MCP 项目 ID 固定为 26；令牌在 `.orbit/mcp.json`，不得复制或输出。

## Commands

```bash
tessc --version                                  # 工具链版本（本机 0.6.25.0）
tessc targets                                    # 受支持目标与宿主标注
tessc fmt src/tui tests examples/src             # 唯一规范格式
tessc check --diagnostics=json src/tui tests examples/src
tessc test --format=json tests/tui_logic_test.tess
tessc test --format=json tests/tui_backend_test.tess
powershell -File build.ps1                       # 产出 dist/tess.tui.<version>.tlb
powershell -File build.ps1 -Platform posix       # 校验 POSIX 后端
tessc run tests/tui_plugin_smoke.tess            # 插件导出层冒烟
powershell -File build.ps1 -OutputDir examples/libs && powershell -File examples/build.ps1
examples/dist/tess_tui_examples.exe              # 端到端：双击等价，显示窗体（无控制台）
tessc fmt --check src/tui tests examples/src
git status --short --untracked-files=all
```

## Layout and conventions

```text
<repo>/
├── VERSION                  # 与 tess.toml [package].version 一致
├── tess.toml                # L2 插件清单（name=tess_tui, root=src/tui/tess.tui.tess）
├── build.ps1                # 打包脚本 → dist/tess.tui.<version>.tlb
├── README.md                # 定位、能力、统一 UI 语法、设计边界、导出 API 表
├── CLAUDE.md                # 本文件
├── doc/                     # 手册与项目规范（只读）
├── src/tui/                 # tess.tui.tess / domain.tess / app.tess / view.tess / win.tess / posix.tess
├── tests/                   # tui_test_helpers / tui_logic_test / tui_backend_test / tui_plugin_smoke
├── examples/                # 独立示例工程（自带 tess.toml 与 build.ps1）
├── libs/                    # 外部依赖 .tlb（如需）
├── dist/  output/           # 产物（不提交）
└── .agents/skills/          # EAZY.RAG 协作技能（不随任务修改）
```

- 包名/别名：`tess_tui`；产物：`tess.tui.<version>.tlb`；导出符号：`tess_tui_<fn>`；
  根模块元数据 `package_name()` = `tess.tui`、`package_platform()` = `win-x64`/`posix-x64`。
- 错误消息统一 `{kind}: {detail}` 前缀，并与 `is_<kind>` 判定函数一致；
  错误类别：`invalid argument`、`parse error`、`platform error`、`not supported`、
  `out of memory`、`closed`、`not found`。
- 统一 UI 语法：`节点 位置参数 key=value`（一行一条），`{}` 显式块，`#` 注释，缩进无语义。
- **标准美化样式**：主题令牌只在 `theme.tess` 定义（light/dark + 间距/字号/控件尺寸）；
  场景属性新增 `theme=`（仅 panel，light|dark）、`style=`（default|title|muted|primary|danger）、
  `font=`（>=0）、`color=`（只接 `#RRGGBB`/`#RGB`）；**受控取值，未知一律 `parse error`**。
  `panel` 不写尺寸时用主题默认 `900x600` 并居中（`DEFAULT_WIDTH/DEFAULT_HEIGHT`），
  节点缺省尺寸/间距/字号/配色均来自 `theme::node_style`，不再硬编码。
- 新增规范/约束时同步更新 `doc/Tess项目规范.md`、`README.md`、`CLAUDE.md` 三处。
  （`doc/` 为历史只读文档，本次仅在 `README.md`、`CLAUDE.md` 同步。）
