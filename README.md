# 本地文字助手 · Local Text Assistant for macOS

[中文](#chinese) · [English](#english)

![划词浮窗 / Floating selection toolbar](assets/selection-toolbar.png)

<a name="chinese"></a>
## 中文

**源码版结果预览**　用 `sh build.sh` 构建。划词处理和截图翻译共用可调整大小的窗口，支持编辑、复制、朗读与停止。关闭窗口会停止朗读。替换前会复核原选区与权限，截图译文不能替换原文。下方 v0.4.3 安装包尚未包含这项更新。可运行 `python3 test_sessions.py` 离线测试日程拆分，测试不会创建待办。

**[v0.4.3 下载](https://github.com/HUANGWennan/local-text-assistant/releases/tag/v0.4.3)** · 选择一个活动标题和 2–8 行日程，点击「加入 To Do」，逐项核对后再创建。每行使用日期、时间段、竖线和地点。不同日期会写进标题，避免同名活动被合并。取消、改期、申请及格式不明确的内容交给原有模型判断。

    Open Studio
    2030年3月1日 10:00–11:00｜Hall A
    2030年3月2日 14:00–15:00｜Hall B



macOS 菜单栏助手。开启辅助功能权限后，在其他应用中选中文字，浮动面板会显示以下操作：

- **英文润色**：把选区译成自然英文，或润色已有英文。
- **译为中文**：把选区译成简体中文。
- **智能清理**：清理多余空格、断行和标点，核对字词与数字是否保留。
- **加入 To Do**：识别独立待办并逐项选择。同一申请的步骤和要求归到一条任务的备注。
- **朗读**：使用 macOS 系统语音朗读中文和英文。朗读时，浮窗按钮会切换成「停止朗读」，也可以从菜单栏停止。

前三项使用本机 Ollama。结果可以编辑、复制，或在应用支持时替换原选区。选区读取和替换取决于前台应用的辅助功能支持。可从菜单栏暂停浮动面板。

PowerPoint 中可在幻灯片正文或演讲者备注里拖选文字，也支持 Shift 加方向键等选区操作。PowerPoint 未通过辅助功能提供选中文字时，助手会临时复制选区，随后还原原剪贴板。该方式取得的选区可用于翻译、朗读等操作，原位替换仍取决于 PowerPoint 是否公开可写选区。

## 截图翻译和识别

- **⌘⇧Z** 框选截图并翻译成简体中文。译文在可编辑窗口中显示，点「复制」才写入剪贴板。
- **⌘⇧Q** 框选并识别截图中的文字和公式，公式用 LaTeX 表示，识别后自动复制。
- 两项均可从菜单栏打开。全局快捷键依赖辅助功能权限，启用时会接管对应快捷键。

## 从源码构建

需要 macOS 26 或更新版本、支持 macOS 26 的 Xcode 命令行工具与系统 Python 3。翻译、清理、截图识别和任务提取还需要安装 [Ollama](https://ollama.com/download/mac)，并先下载模型。

```sh
ollama pull qwen3.5:4b
sh build.sh
open "build/Local Text Assistant.app"
```

从菜单栏选择「启用选区功能」并按系统提示开启辅助功能权限。使用截图功能时另需屏幕录制权限。权限变更后可能需要重新打开应用。

## 可选 · 连接 Microsoft To Do

安装 [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/install-powershell-on-macos)，然后在仓库目录运行：

```sh
pwsh -NoProfile -Command 'Install-Module Microsoft.Graph.Authentication -Scope CurrentUser'
pwsh -NoProfile -File ./graph_todo.ps1 -Operation connect
```

按提示在 Microsoft 官方登录页面完成设备登录。默认使用个人 Microsoft 账号。工作或学校账号可用 `-Tenant organizations` 重试，能否授权取决于组织策略。应用使用委托权限 `Tasks.ReadWrite`，写入登录账号的默认 Tasks 列表。登录过期时可重新运行连接命令。

任务先在本机提取。识别到多项时，勾选要加入的任务。单条任务、带备注或待核对的任务可在确认窗口修改标题、截止日期和备注。同一申请的原文可作为备注保留，具体的截止时间和时区也会留在备注里。

确认后，所选任务的标题、截止日期及备注会发给 Microsoft Graph。授权缓存、账号与列表绑定以及用于防重复提交的记录均保存在本机。

## 数据处理

模型请求使用本机回环地址。截图在处理过程中写入临时目录，识别结束后删除。模型可能误识别公式符号或日期，请在使用前核对预览。

---

<a name="english"></a>
## English

**Source build preview**　Run `sh build.sh` for the resizable result editor. Both selected text and screenshot translations support editing, copying and speech. Closing the window stops playback. Replacement checks the original selection and write permissions and is unavailable for screenshots. The [v0.4.3 binary](https://github.com/HUANGWennan/local-text-assistant/releases/tag/v0.4.3) predates this change.

v0.4.3 splits a shared heading and 2–8 dated time ranges with pipe-separated locations into separate drafts. Review each draft before creation. Run `python3 test_sessions.py` offline to check this feature without creating tasks.


A macOS menu-bar helper. With Accessibility permission, select text in another app to bring up a floating panel:

- **Polish English:** translate to natural English or edit existing English.
- **Translate into Chinese:** translate the selection into Simplified Chinese.
- **Clean up:** tidy spaces, line breaks, and punctuation; check that words and numbers were retained.
- **Add to To Do:** extract tasks and select each one to add. Keep related steps for the same application in one task's notes.
- **Read aloud:** use macOS voices for Chinese and English. The floating button switches to Stop Reading during playback. You can also stop from the menu bar.

The first three actions use local Ollama. Edit or copy the result, or replace the selection in apps that support it. Reading and replacing selections depend on the frontmost app's Accessibility support. The floating panel can be paused.

### Screenshots

- **⌘⇧Z** captures a selected area and translates it to Simplified Chinese. The result appears in an editable window and is copied only when you click **Copy**.
- **⌘⇧Q** extracts screenshot text and formulas, represents formulas as LaTeX, and copies the result automatically.
- Both commands are available from the menu bar. Global shortcuts require Accessibility permission and take over those key combinations while enabled.

### Build and run

Requires macOS 26+, compatible Xcode Command Line Tools, and system Python 3. Translation, cleanup, OCR, and task extraction also require [Ollama](https://ollama.com/download/mac) and a local model:

```sh
ollama pull qwen3.5:4b
sh build.sh
open "build/Local Text Assistant.app"
```

Enable selection features from the menu bar and grant Accessibility permission. Screenshots also require Screen Recording permission. You may need to reopen the app after changing permissions.

### Optional Microsoft To Do integration

Install [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/install-powershell-on-macos) and run:

```sh
pwsh -NoProfile -Command 'Install-Module Microsoft.Graph.Authentication -Scope CurrentUser'
pwsh -NoProfile -File ./graph_todo.ps1 -Operation connect
```

Follow Microsoft's device sign-in. Personal accounts are the default; work or school accounts can try `-Tenant organizations`, subject to organizational policy. The app uses delegated `Tasks.ReadWrite` and writes to the account's default Tasks list. Re-run the connection command if sign-in expires.

Tasks are extracted locally. Review the selection, titles, due dates, and notes before sending. The original request and exact deadline or time zone can be retained in notes. Only confirmed task details go to Microsoft Graph. Authorization cache, account or list bindings, and deduplication records stay on the Mac.

### Data handling

Model requests go to a loopback address. Screenshots are stored temporarily during processing and removed after recognition. Check the preview for misread formula symbols or dates.
