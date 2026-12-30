# Tess.Tui 示例工程

独立 L2 插件宿主工程：单入口 + 子命令，演示 `tess_tui` 的统一 UI 语法与导出 API。

## 子命令

| 子命令 | 说明 |
| --- | --- |
| `info` | 打印包名、版本、平台、后端标签、能力位与主屏尺寸 |
| `demo` | 自动化自检（包名、场景节点数、按钮数、标题文本、能力位、屏幕宽度），成功输出 `tui: ok` |
| `scene` | 打印示例场景文本（统一 UI 语法） |
| `form` | 校验示例场景并尝试挂载（win32 后端返回 `not supported`，gtk 后端真实创建控件） |
| （无参数） | 打印用法 |

## 目录结构

```text
examples/
├── tess.toml            # 示例清单（tess_tui_examples，引用 libs/tess.tui.<version>.tlb）
├── build.ps1            # 示例构建脚本 → examples/dist/tess_tui_examples[.exe]
├── README.md
├── src/main.tess        # 单入口 + 子命令
├── libs/                # 放置根构建产出的 .tlb（不纳入 Git）
└── dist/                # 示例可执行产物（不纳入 Git）
```

## 准备 `.tlb`

在仓库根目录执行（把根 `.tlb` 产出到 `examples/libs`）：

```powershell
powershell -File build.ps1 -OutputDir examples/libs
```

## 构建

```powershell
powershell -File examples/build.ps1
```

脚本会先校验 `examples/tess.toml` 引用的 `.tlb` 存在，再以 `--plugin-mode=static` 编译
`src/main.tess`，产物输出到 `examples/dist/tess_tui_examples[.exe]`。

## 运行

```powershell
examples/dist/tess_tui_examples.exe demo
examples/dist/tess_tui_examples.exe info
examples/dist/tess_tui_examples.exe scene
examples/dist/tess_tui_examples.exe form
```

`demo` 预期输出：

```text
tui: ok
```

## 检查与格式化

```powershell
tessc fmt --check examples/src
tessc check --diagnostics=json examples/src
```
