# 📦 AGY Meme 表情包插件安装与使用指引

> 本指引专门面向**用户**以及**正在协助用户安装的 AI 助手（Prompt for Assistant）**。  
> 目标：将本插件无差错地安装到 Antigravity（反重力）中，并立即可用。

---

## 🤖 致正在协助用户的 AI 助手（Prompt for Assistant）

你好！如果用户把这个压缩包发送给你并说「帮我安装这个插件」，请按以下步骤执行：

### 🎯 核心原理
Antigravity 全局插件的标准安装目录为用户的全局配置目录：
- **Windows**: `~/.gemini/config/plugins/agy-meme` （即 `C:\Users\<当前用户名>\.gemini\config\plugins\agy-meme`）
- **macOS / Linux**: `~/.gemini/config/plugins/agy-meme` （即 `$HOME/.gemini/config/plugins/agy-meme`）

### ⚡ 推荐方案：直接运行一键安装脚本
在终端中执行以下命令（根据用户系统选择）：

**Windows (PowerShell)**:
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

**macOS / Linux (Bash)**:
```bash
bash ./install.sh
```

脚本会自动完成：
1. 检测用户主目录并创建 `~/.gemini/config/plugins/agy-meme`
2. 完整复制所有插件资源（包括 64 张哈基米表情图片）
3. 自动将 `rules/AGENTS.md` 和 `skills/meme-core/SKILL.md` 中的 `{PLUGIN_DIR}` 替换为本机实际绝对路径（正斜杠规范）
4. 校验文件完整性并输出结果

---

### 🛠️ 备用方案：AI 手动文件操作安装（如果无法执行脚本）
如果环境受限无法执行脚本，AI 请使用文件工具执行以下 3 步：

1. **确定目标路径**：
   获取用户主目录，目标目录为 `<USER_HOME>/.gemini/config/plugins/agy-meme`  
   （Windows 下例如 `C:/Users/username/.gemini/config/plugins/agy-meme`，路径统一转为正斜杠 `/`）

2. **复制文件**：
   将本插件解压目录内的所有文件复制到目标目录，确保目录结构保持：
   ```text
   ~/.gemini/config/plugins/agy-meme/
   ├── plugin.json
   ├── assets/logo.jpg
   ├── rules/AGENTS.md
   ├── skills/meme-core/SKILL.md
   └── packs/
       ├── hakimi/ (含 pack.json 及 assets/ 下 64 张 png)
       └── user-custom/ (含 pack.json 及 assets/)
   ```

3. **路径适配**：
   读取目标目录中的 `rules/AGENTS.md` 和 `skills/meme-core/SKILL.md`，将所有的 `{PLUGIN_DIR}` 替换为目标目录的实际绝对路径（使用正斜杠，如 `C:/Users/username/.gemini/config/plugins/agy-meme`），然后写回。

4. **告知用户**：
   安装完成后，提示用户：  
   「✅ AGY Meme 表情包插件已安装成功！请在 Antigravity 中重启软件或打开 Customizations（自定义）页面，即可立即体验表情包互动！」

---

### ⌨️ (可选) 输入框表情选择器补丁 —— 仅 Windows，需用户明确同意

以上步骤已完成插件的全部核心功能。`apply_patch.ps1` 是**可选**的客户端增强（会修改 Antigravity 安装目录下的 `resources\app.asar`，脚本自带备份与校验）。

- **只有在用户明确表示需要「输入框表情按钮 / 表情选择器」时才执行**，不要默认执行。
- **切勿**在 Antigravity 内部终端直接执行 `-AutoRestart`（会中止自身宿主进程）。请引导用户在**外部 PowerShell** 中运行以下一条命令完成关闭客户端、写入补丁、注册更新自愈启动器并重启：
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME\.gemini\config\plugins\agy-meme\apply_patch.ps1" -AutoRestart
  ```
  （若当前已手动完全退出 Antigravity，也可以不带 `-AutoRestart` 直接运行。）
- **更新后自动恢复（v1.2.0+）**：默认会启用零常驻轻量启动器接管桌面 / 开始菜单快捷方式（保留原参数与图标），之后 Antigravity 自动更新覆盖 `app.asar` 时，下次打开客户端会自动重打补丁无需人工干预；如需禁用快捷方式接管可附加 `-NoLauncher`。
- **检查状态**：`powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME\.gemini\config\plugins\agy-meme\apply_patch.ps1" -Verify`
- **卸载（并还原快捷方式）**：在外部 PowerShell 运行：
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME\.gemini\config\plugins\agy-meme\uninstall_patch.ps1" -AutoRestart
  ```

---

## 👤 面向用户的快捷安装指南

### 快捷安装方式（双击或命令行）
1. 将下载的 `agy-meme.zip` 解压到任意临时目录。
2. **Windows 用户**：右键 `install.ps1` 选择「使用 PowerShell 运行」（或打开终端运行 `powershell -ExecutionPolicy Bypass -File .\install.ps1`）。
3. **macOS / Linux 用户**：终端运行 `bash ./install.sh`。
4. 重启 Antigravity 客户端即可！

### 如何验证安装成功
1. 打开 Antigravity。
2. 点击右侧或设置中的 **Plugins** / **Customizations**。
3. 看到列表中有 **「AGY Meme 表情包」**，且处于启用状态。
4. 在聊天中发送：`:元气招手:` 或「发个表情看看」，AI 即刻回复精美哈基米表情贴图！
