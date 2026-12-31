# Tess.Tui 示例工程

独立 L2 插件宿主工程：一个**纯 GUI 程序**——双击可执行文件即可显示窗体，没有命令行子命令，
也不弹出控制台窗口。它演示 `tess_tui` 的统一 UI 语法与导出 API。

## 运行

```powershell
examples/dist/tess_tui_examples.exe      # 双击等价：显示示例窗体，关闭窗体即退出
```

窗体内含标签、输入框、复选框与按钮，由一段统一 UI 语法文本描述（**不写窗体尺寸**，
由 Tess.Tui 的标准美化主题给出默认尺寸 `900x600`）：

```text
panel main "Tess.Tui 示例" {
  col body pad=16 gap=12 {
    label title "请输入姓名" style=title
    label hint "标准主题：浅色 · 14px · 控件高 30" style=muted
    input name placeholder="Your name"
    check agree "同意" checked=true
    row actions gap=8 {
      button submit "确定" style=primary
      button cancel "取消"
    }
  }
}
```

窗体默认尺寸、控件高度/宽度、字号码、间距、字色一律来自主题令牌（`src/tui/theme.tess`），
因此不需要在场景里逐个写尺寸与颜色；`panel ... theme=dark` 可切成深色主题。

Windows 构建产物是 **Windows GUI 子系统**（PE 可选头 Subsystem = 2），所以双击时不创建
控制台窗口；程序退出码 0 表示正常关闭。开发期也可以 `tessc run src/main.tess` 运行（带终端
便于观察错误输出）。

> PowerShell 注意：Windows PowerShell 5.1 对 GUI 子系统程序不会同步等待，直接
> `& examples/dist/tess_tui_examples.exe` 会立即返回。需要观察退出码时用
> `Start-Process -Wait -PassThru`。

## 目录结构

```text
examples/
├── tess.toml            # 示例清单（tess_tui_examples，引用 libs/tess.tui.<version>.tlb）
├── build.ps1            # 示例构建脚本 → examples/dist/tess_tui_examples[.exe]
├── README.md
├── src/main.tess        # 单入口：挂载示例场景并跑事件循环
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
`src/main.tess`，产物输出到 `examples/dist/tess_tui_examples[.exe]`；Windows 上最后把 PE
可选头的 Subsystem 字段改写为 `2`（`IMAGE_SUBSYSTEM_WINDOWS_GUI`），双击只显示窗体、不弹
控制台。

## 检查与格式化

```powershell
tessc fmt --check examples/src
tessc check --diagnostics=json examples/src
```
