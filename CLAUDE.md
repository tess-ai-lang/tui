# CLAUDE.md — Tess.Tui

> GUI frame for the Tess language（EAZY.RAG 项目 ID: 26）

## Project overview

Tess.Tui 是 Tess 语言的 GUI 框架仓库，按《Tess 项目规范》以 Tess L2 插件（.tlb 专用库）形式交付，目标平台为 Windows x86-64 与 Linux x86-64。

**当前状态：仓库处于初始化阶段，尚无任何源码、清单、构建脚本或测试。** 现有内容只有：`README.md`、`LICENSE`、`doc/`（语言手册 + 项目规范）、`.agents/skills/`（EAZY.RAG 协作技能）、`.orbit/mcp.json`（MCP 配置，含令牌，不提交）。

## Reference documentation

- `doc/Tess开发手册-v0.6.23.md` — 语言语法、类型系统、标准库、tessc 工具链、插件/FFI/诊断。
- `doc/Tess项目规范.md` — 仓库布局、分层、命名、tess.toml、build.ps1、测试、示例、文档与 Git 规范（本仓库的主要依据）。

## Current state

- 工具链：本机 `tessc 0.6.25.0 (M0-M17 toolchain)`（手册记录到 v0.6.23，以 `tessc --version` 与诊断码为准）。
- 源码文件：无。`tess.toml`、`VERSION`、`build.ps1`、`src/`、`tests/`、`examples/` 均待建。
- 验证程度：仅文档就绪；未做任何构建/测试验证。

## Important constraints

1. **语言硬规则**：语句必须 `;` 结尾；条件必须加括号；必须显式 `return` 与显式函数签名；无隐式转换/重载/宏/三元/链式比较/truthiness/null/异常（用 `Option` 与 `Result`）；`where` 是保留字；用 `format(...)` 而非 `format!`。
2. **FFI 边界**：`extern [ "库名" ] fn name(...) -> Ret;` 无函数体；参数仅 `Int`/`Float64`，返回仅 `Int`/`Float64`/`Unit`；只能在 `unsafe { ... }` 内调用；库名为纯库名（如 `user32.dll`、`libX11.so.6`）；不支持字符串/指针/结构体/回调/变参 → GUI 句柄以 `Int` 传递。
3. **插件导出层**只用 FFI 安全类型（`&String`、`&[UInt8]`、`String`、`[UInt8]`、`Int`、`Bool`、`Unit`、`Result<String|Int|Unit|Bool, Error>`）；`&String`/`&[UInt8]` 先复制为本地值；参数名不得与函数名相同；`pub fn` 集合与 `[lib.exports]` 一一对应。
4. **模块与依赖**：一文件一模块，跨文件必须 `import "x.tess" as x;`（相对路径、`/` 分隔）；禁止循环导入（E3007）；分层单向无环：纯逻辑层 ← 封装层 ← 根导出层；平台后端只依赖纯逻辑层。
5. **清单坑**：v0.6.7 起 `[plugins.*]` 移除 `path`（E9004）；`output`/`plugin-output` 不得为绝对路径或含 `..`（E9007）；`static` 构建命中 `export = "dynamic"` 依赖报 E4020。
6. **工具链坑**：跨模块 `pub const` 直接比较可能触发 E4008 → 先绑定带类型局部变量；`tessc build`/`run` 只接受单个文件，`check`/`test`/`fmt`/`doc` 接受目录；POSIX 侧 `memset` 是 unsafe 内建，不可再 `extern fn`。
7. **构建脚本**：幂等、每步回显原始命令、失败即 `throw`；POSIX 后端在系统临时目录暂存（`finally` 清理），不得写入仓库；写文件统一 UTF-8 无 BOM。
8. **Git 纪律**：不自行开分支、不自动提交/推送；`.mcp.json`、`.orbit/`、`dist/`、`output/`、`*.exe`、`examples/libs/*.tlb` 不提交；不改动 `doc/` 历史文档与 `.agents/skills/eazy-rag-*`。
9. **协作工具**：EAZY.RAG MCP 项目 ID 固定为 26；令牌在 `.orbit/mcp.json`，不得复制到其它文件或输出。

## Commands

```bash
tessc --version                                  # 工具链版本（本机 0.6.25.0）
tessc targets                                    # 受支持目标与宿主标注
tessc fmt src tests examples/src                 # 唯一规范格式
tessc check --diagnostics=json src tests examples/src
tessc test --format=json tests/tui_logic_test.tess
tessc test --format=json tests/tui_backend_test.tess
powershell -File build.ps1                       # 产出 dist/tess.tui.<version>.tlb
powershell -File build.ps1 -Platform posix       # 校验 POSIX 后端
tessc run tests/tui_plugin_smoke.tess            # 插件导出层冒烟
powershell -File build.ps1 -OutputDir examples/libs && powershell -File examples/build.ps1
tessc fmt --check src tests examples/src
git status --short --untracked-files=all
```

## Layout and conventions

```text
<repo>/
├── VERSION                  # 与 tess.toml [package].version 一致
├── tess.toml                # L2 插件清单（name=tess_tui, root=src/tui/tess.tui.tess）
├── build.ps1                # 打包脚本 → dist/tess.tui.<version>.tlb
├── README.md                # 定位、能力、设计边界、导出 API 表
├── CLAUDE.md                # 本文件
├── doc/                     # 手册与项目规范（只读）
├── src/tui/                 # tess.tui.tess / domain.tess / 封装层 / win.tess / posix.tess
├── tests/                   # tui_logic_test / tui_backend_test / tui_plugin_smoke
├── examples/                # 独立示例工程（自带 tess.toml 与 build.ps1）
├── libs/                    # 外部依赖 .tlb（如需）
├── dist/  output/           # 产物（不提交）
└── .agents/skills/          # EAZY.RAG 协作技能（不随任务修改）
```

- 包名/别名：`tess_tui`；产物：`tess.tui.<version>.tlb`；导出符号：`tess_tui_<fn>`；根模块元数据 `package_name()` = `tess.tui`、`package_platform()` = `win-x64`/`posix-x64`。
- 错误消息统一 `{kind}: {detail}` 前缀，并与 `is_<kind>` 判定函数一致。
- 新增规范/约束时同步更新 `doc/Tess项目规范.md`、`README.md`、`CLAUDE.md` 三处。
