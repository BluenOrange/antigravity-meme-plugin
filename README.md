# 🎭 AGY Meme 表情包插件 (Antigravity Plugin)

<p align="center">
  <img src="assets/logo.jpg" width="128" height="128" alt="AGY Meme Logo" style="border-radius: 20%;" />
</p>

**AGY Meme 表情包插件** 是专为 Google Antigravity 设计的情绪化表情包互动插件。支持 AI 根据对话情绪自动发图、文字 Token 斗图、AI 自动学习用户新图，并原生支持多表情包库扩展。

> [!NOTE]
> **🎨 素材版权与原创致谢声明**：
> 该插件灵感来源yyh在dsh-market上发布的dsh-meme，并借鉴了部分功能。
> 本插件内建的 64 张「哈基米」猫耳娘 Q 版表情包素材**非本人原创**，素材版权均归原作者所有！  
> 特别感谢原作者的精彩创作与无私分享，原作品 B 站出处链接：  
> 🔗 **[\[Gemini\]A创聊天表情64张_哔哩哔哩_bilibili](https://www.bilibili.com/video/BV1F34G6BEVA/?vd_source=fa37798b584fd71f54c6564e37ef4d3e#reply320132746737)**

---

## 🖼️ 效果展示 (Preview)

### 1. 情绪驱动自动发图与对话互动
在闲聊、互动、被夸或任务完成时，AI 会根据语境主动挑选最贴切的表情贴图进行生动回应：
<p align="center">
  <img src="assets/preview-chat.jpg" width="720" alt="情绪驱动发图展示" />
</p>

### 2. AI 自动学图与自创表情收录
在对话中直接发送任意自创或外部表情图，AI 会自动识别情绪含义、智能命名并持久化收录到自定义表情库：
<p align="center">
  <img src="assets/preview-learn.jpg" width="720" alt="AI 自动学图展示" />
</p>

### 3. Antigravity 原生插件面板
完全契合 Antigravity 官方插件规范，支持在设置面板中直接查看、管理与一键启停：
<p align="center">
  <img src="assets/preview-plugin.jpg" width="720" alt="插件管理面板展示" />
</p>

---

## ✨ 核心特性

- **情绪驱动自动发图**：在闲聊互动、被夸、被调侃、日常关怀、工作里程碑（测试通过、任务完成）时，AI 会主动挑选最贴切的表情发送。
- **文字 Token 识别斗图**：
  - `:表情名:` 格式 — 如 `:元气招手:`, `:laugh:`, `:哭:`, `:开心:`, `:angry:`, `:cool:`
  - `/meme 关键词` 格式 — 如 `/meme 笑`, `/meme think`, `/meme 庆祝`
- **默认内建 64 张「哈基米」Q 版猫耳娘表情**：全套透明背景 256×256 PNG 贴图，涵盖开心、心动、得意、搞怪、尴尬、难过、暴怒、震惊、思考等 11 类情绪。（原素材出处：**[\[Gemini\]A创聊天表情64张_哔哩哔哩_bilibili](https://www.bilibili.com/video/BV1F34G6BEVA/?vd_source=fa37798b584fd71f54c6564e37ef4d3e#reply320132746737)**）
- **AI 自动学图与多库扩展**：用户发送新表情图片时，AI 自动识别情绪并收录到 `user-custom` 表情包，持久化留存供后续随时使用。
- **精致行内贴图尺寸**：严格规范输出宽高（`width="140"`），原生小巧精致，绝不占满全屏。

---

## 🎨 如何添加 / 上传自创表情包？

本插件支持两种自创表情包添加方式：

### 方案 A：直接在聊天中发图让 AI「自动学图」（最推荐，零门槛）
1. 在与 AI 的日常对话中，直接将你的表情包图片**复制粘贴或上传拖入输入框发送**。
2. AI 会自动识别该图片为表情包，自动解析其表达的情绪与含义。
3. AI 会为其命名并生成专属 Token（例如提示：*已收录至 user-custom，标注为：极其靠谱 ✨*）。
4. 随后这张图片会被**永久保存**在用户表情包库中，以后只要输入 `:极其靠谱:` 或 `/meme 靠谱`，AI 就会主动发出这张自创图！

### 方案 B：手动批量上传至本地表情目录
如果你想批量导入自己的整套表情包：
1. 打开本地插件目录中的用户自定义包路径：
   - **Windows**: `C:\Users\<你的用户名>\.gemini\config\plugins\agy-meme\packs\user-custom\assets\`
   - **macOS / Linux**: `~/.gemini/config/plugins/agy-meme/packs/user-custom/assets/`
2. 将你的 PNG 图片复制到该 `assets/` 目录下，文件名推荐采用规范格式：`{两位编号}_{描述}_{emoji}.png`（例如 `03_给大佬递茶_🍵.png`）。
3. 打开同级的 `packs/user-custom/pack.json`，将里面的 `"count"` 字段更新为你当前的图片总数。
4. 重启 Antigravity 或刷新会话，AI 即可识别并开始使用新表情！

> 💡 **支持多套独立表情包扩展**：  
> 你还可以在 `packs/` 目录下新建独立的表情包文件夹（例如 `packs/genshin/`、`packs/cat-daily/`），只需在其下放置 `pack.json` 和 `assets/` 文件夹即可实现多套表情库切换与管理！

---

## ⌨️ (可选) 输入框表情选择器补丁 —— 仅 Windows

除了让 AI 发图，插件还附带一个**可选**的客户端增强补丁：在 Antigravity 输入框旁注入表情选择按钮，点选即可插入 `:表情名:` Token，并让你发出的消息里的 Token 直接渲染成小贴图。

- **安装补丁（推荐一条命令，自动关闭并重启 AGY）**：在**外部 PowerShell** 中运行：  
  `powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\plugins\agy-meme\apply_patch.ps1" -AutoRestart`
  - 若当前已经手动退出 Antigravity，也可不加 `-AutoRestart` 直接运行 `apply_patch.ps1`。
- **更新后无感自动续命（v1.2.0 新增，默认开启）**：  
  执行 `apply_patch.ps1` 后会自动启用**零常驻轻量自愈启动器**（`launch.vbs` + `agy_launcher.js`），将桌面 / 开始菜单的 `Antigravity` 快捷方式接管为「启动前毫秒级自检」并保留原有启动参数与图标。以后每次 Antigravity 自动更新覆盖 `app.asar` 后，**下次点击快捷方式打开 AGY 时会在启动前瞬间自动重打补丁并恢复**，完全无需记忆命令。
  - 如不希望修改快捷方式，可在执行时附加 `-NoLauncher` 参数。
- **检查补丁与启动器状态**：  
  `powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\plugins\agy-meme\apply_patch.ps1" -Verify`
- **卸载补丁（并自动还原快捷方式）**：在外部 PowerShell 运行：  
  `powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\plugins\agy-meme\uninstall_patch.ps1" -AutoRestart`

> [!WARNING]
> 该补丁会修改 Antigravity 安装目录下的客户端文件（`resources\app.asar`）。脚本会先自动备份为 `app.asar.backup_agymeme`，并在替换前做完整性校验；若多插件共用更新自愈启动器，仅在最后一个插件也卸载后才还原快捷方式为原版直连 `Antigravity.exe`。**不打补丁也完全不影响 AI 自动发图、Token 斗图、自动学图等核心功能。**

---

## 🚀 安装方法

请查看配套的 [INSTALL.md](INSTALL.md)。  
- **Windows**: 运行 `powershell -ExecutionPolicy Bypass -File .\install.ps1`
- **macOS / Linux**: 运行 `bash ./install.sh`
- **或直接把压缩包/网页链接扔给你的 AI**，AI 会读取 `INSTALL.md` 自动为你完成安装！

---

## 📂 插件目录结构

```text
agy-meme/
├── plugin.json              # 插件核心清单元数据
├── README.md                # 插件使用文档（含原作者版权致谢、效果展示、自创表情说明）
├── INSTALL.md               # 自动化安装指引（AI 优先读取）
├── install.ps1              # Windows 一键全自动安装配置脚本
├── install.sh               # macOS/Linux 一键全自动安装配置脚本
├── apply_patch.ps1          # (可选) Windows 输入框补丁（支持 -AutoRestart / -Verify / -NoLauncher）
├── uninstall_patch.ps1      # (可选) 卸载输入框补丁并自动取消/还原自愈启动器
├── final_injector.js        # (可选) 输入框补丁注入代码
├── asar_patcher.js          # (可选) app.asar 安全重打包工具
├── agy_launcher.js          # (可选) 更新后自动补丁续命核心逻辑 (v1.2.0 新增)
├── launcher_setup.ps1       # (可选) 轻量级零常驻快捷方式接管/还原管理器 (v1.2.0 新增)
├── assets/
│   ├── logo.jpg             # 插件图标
│   ├── preview-chat.jpg     # 效果展示图：自动发图互动
│   ├── preview-learn.jpg    # 效果展示图：AI 自动学图
│   └── preview-plugin.jpg   # 效果展示图：插件面板
├── rules/
│   └── AGENTS.md            # 始终生效规则（自动发图、Token 匹配、学图规则）
├── skills/
│   └── meme-core/
│       └── SKILL.md         # 表情包核心技能与 64 个表情对照表
└── packs/
    ├── hakimi/              # 默认 64 张哈基米表情包
    │   ├── pack.json
    │   └── assets/          # 64 张高清透明 PNG
    └── user-custom/         # 用户自定义学习表情包目录
        ├── pack.json
        └── assets/
```

---

## 💡 互动示例

- **打招呼**：`猫猫嗨！` → 回复带招手贴图 😄
- **Token 触发**：`:元气招手:` / `/meme 庆祝`
- **要求发图**：`用表情包回我一个`
- **学新图**：直接把一张表情图发送给 AI，AI 会自动标注并保存！

---

## 📝 更新日志 (Changelog)

### v1.2.0
- 🛡️ **更新后无感自动续命（轻量启动器）**：新增 `agy_launcher.js` 与 `launcher_setup.ps1`（与 `agy-cot-zh`、`agy-conv-stats` 共享同一套零常驻 `~/.gemini/config/agy-launcher/` 启动器）。运行 `apply_patch.ps1` 后自动接管桌面 / 开始菜单 `Antigravity` 快捷方式（无黑窗闪烁、完整保留原有图标与启动参数如 `--remote-debugging-port=0`）；每次启动前仅花毫秒级检查 `app.asar`，若发现 AGY 刚更新导致补丁被洗掉则自动重打补丁再拉起客户端。
- ⚡ **补丁脚本体验升级**：`apply_patch.ps1` 与 `uninstall_patch.ps1` 新增 `-AutoRestart`、`-Verify`、`-ExpectPatched`、`-NoLauncher` 参数及宿主进程保护；卸载最后一个插件时自动还原原始快捷方式。
- 📦 **升级无损保留自定义表情**：`install.ps1` 升级安装时自动保留用户已通过 AI 学图积累的 `packs/user-custom/`。

### v1.1.0
- 🔧 **输入框补丁全面适配新版 Antigravity**：新增 `asar_patcher.js`，支持直接对 `app.asar` 安全重打包注入（兼容旧版解包 `resources\app` 目录）。
- 🛡️ 补丁前自动备份原版 `app.asar`，写入前做偏移连续性 + SHA-256 完整性校验，原子替换，失败不损坏客户端。
- 🤝 可与其他 AGY 客户端补丁（如会话统计栏、推理等级滑条）共存，卸载时只剥离 AGY Meme 自己的区块。
- 📍 自动定位 Antigravity 安装目录（默认目录或正在运行的进程路径），不再依赖固定路径。
- 🐛 修复 `install.ps1` 在 Windows 自带 PowerShell 5.1 下因编码问题无法运行的 bug。

### v1.0.0
- 🎉 首次发布：情绪驱动自动发图、文字 Token 斗图、AI 自动学图、64 张哈基米表情、一键安装脚本。

---

## 🙏 鸣谢与版权声明 (Credits)

**特别鸣谢**：  
本插件内建的 64 张「哈基米」猫耳娘 Q 版表情包素材**非本人原创**，素材版权均归原作者所有！  
再次感谢原作者在 B 站的精彩创作与分享：  
👉 **[\[Gemini\]A创聊天表情64张_哔哩哔哩_bilibili](https://www.bilibili.com/video/BV1F34G6BEVA/?vd_source=fa37798b584fd71f54c6564e37ef4d3e#reply320132746737)**  

本仓库仅对表情资源进行了 Antigravity 插件适配、自动化路径封装、规则配置与一键安装脚本开发，供广大 AI 爱好者交流与学习使用。
