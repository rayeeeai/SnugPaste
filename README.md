# 贴贴 · SnugPaste

> 连续复制，顺序贴完。纯原生 macOS 13+ 粘贴栈效率剪贴板，支持 5 国语言（简体中文 / 繁體中文 / English / 日本語 / 한국어），附带 Rive 矢量互动桌面小羊。

- **在线互动官网（GitHub Pages）**：[https://rayeeeai.github.io/SnugPaste/](https://rayeeeai.github.io/SnugPaste/)
- **直接下载安装包（macOS Universal）**：[下载 SnugPaste-macOS.dmg](https://github.com/rayeeeai/SnugPaste/releases/latest/download/SnugPaste-macOS.dmg) · [下载 SnugPaste-macOS.zip](https://github.com/rayeeeai/SnugPaste/releases/latest/download/SnugPaste-macOS.zip) · [查看全部 Releases](https://github.com/rayeeeai/SnugPaste/releases/latest)

## 核心特性

- **活体粘贴栈（LIFO / FIFO）**：
  - 连续复制多条信息一次入栈，按 `⌘V` 顺序贴完，告别窗口来回切换。
  - 支持自由拖拽重排卡片顺序、自定义每条可贴次数（`− ×N +`），以及 3 种重复复制策略（连续重复自动累加次数 / 独立新项 / 防误触去重）。
  - 一键切换**倒序栈（LIFO）**与**顺序队列（FIFO）**，并可选「空栈后自动切回传统模式」。
- **结构化与多符号智能拆分**：
  - 按段落拆分可自动识别文章标题、正文与嵌套列表块，不再把标题揉进正文或把列表拆碎。
  - 支持按句子、按行、按表格列拆分，也支持**自定义多个同级拆分符号**（如同时按 `。`、`！`、`？` 拆分）并选择是否保留分隔符。
- **空格网页预览 · Shift 多选 · 回收站与 `⌘Z` 撤销**：
  - 选中链接按 `Space`（空格）即可在内置无痕 `WKWebView` 中直接浏览完整网页正文；色值、代码、脱敏手机号均支持原生快速查看。
  - 支持 `Shift` 区间多选、`⌘` 点选与键盘 `⌫` 批量移入回收站；回收站默认**不自动倾倒**（也可按需设为 1 / 7 / 30 天自动清理），按 `⌘Z` 即可连同栈内顺序与剩余次数完整复原。
- **Rive 矢量桌面小羊**：
  - 原生 `Sheep.riv` 状态机驱动，支持 `25%–250%` 无损缩放、自定义空闲动作与间隔（办公、喝茶、听音乐、看书、眨眼），双击小羊秒切栈模式（竖耳）与传统模式（垂耳）。
- **多语言与端侧安全**：
  - 原生 `.lproj` 代码与文案分离架构，支持在设置中一键热切换 **简体中文、繁體中文、English、日本語、한국어**（或默认跟随 macOS 系统语言）。
  - 11 类智能语义识别（链接、色值、代码、邮箱、隐私脱敏手机号等），并针对日常对话防误判。
  - 历史记录通过 macOS Keychain 密钥进行 **AES-256-GCM 本地加密**，零账号零上传；内置 4 套苹果原生材质主题与 5 套可切换菜单栏图标（默认保留线稿小羊）。

## 首次打开提示

本应用为开源自签名版本。拖入「应用程序」后若系统提示无法验证开发者，可右键应用选择「打开」，或在终端执行：

```bash
xattr -cr /Applications/贴贴.app && open /Applications/贴贴.app
```

## 从源码构建与自检

安装 Xcode 或 Command Line Tools 后运行：

```bash
./build-app.sh dist
```

构建完成后将生成支持 Apple Silicon 与 Intel 的通用二进制 `dist/贴贴.app`：

- `dist/贴贴.app/Contents/MacOS/StackPaste --self-check`：运行全套 18 组自动化自检（涵盖栈/队列、多符号与结构化拆分、Shift 多选与回收站撤销、模式隔离、无光标防误弹、5 语言本地化、加密备份与快捷键匹配）。
- `dist/贴贴.app/Contents/MacOS/StackPaste --preview`：使用内置示例数据启动预览模式。
