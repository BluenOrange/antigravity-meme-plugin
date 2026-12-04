# AGY Meme Plugin Installer for Windows
param(
    [string]$TargetDir
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "🚀 开始安装 AGY Meme 表情包插件 (Windows)..." -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

# 1. 确定源目录
$sourceDir = $PSScriptRoot
if (Test-Path (Join-Path $sourceDir "plugin.json")) {
    $pluginSource = $sourceDir
} elseif (Test-Path (Join-Path $sourceDir "agy-meme\plugin.json")) {
    $pluginSource = Join-Path $sourceDir "agy-meme"
} else {
    Write-Error "❌ 未找到 plugin.json，请确认脚本在 agy-meme 目录下运行！"
    exit 1
}

# 2. 目标安装路径
$userHome = if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }
if (-not $TargetDir) {
    $TargetDir = Join-Path $userHome ".gemini\config\plugins\agy-meme"
}
Write-Host "目标安装路径: $TargetDir" -ForegroundColor Gray

if (-not (Test-Path $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
}

# 3. 复制插件完整文件（保留已有 user-custom 自定义表情包）
$srcFull = [System.IO.Path]::GetFullPath($pluginSource).TrimEnd('\', '/')
$dstFull = [System.IO.Path]::GetFullPath($TargetDir).TrimEnd('\', '/')
if ($srcFull -ieq $dstFull) {
    Write-Host "ℹ️ 当前已在目标插件目录中运行，跳过文件复制。" -ForegroundColor Gray
} else {
    Write-Host "正在复制插件文件..." -ForegroundColor Yellow
    $hasCustomPack = Test-Path (Join-Path $TargetDir "packs\user-custom\pack.json")
    $excludeNames = @(".git", ".github", ".gitignore", ".gitattributes")
    Get-ChildItem -Path $pluginSource -Force | ForEach-Object {
        $name = $_.Name
        if ($excludeNames -contains $name) { return }
        if ($name -like "*.zip" -or $name -like "*.log" -or $name -like "*.tmp*") { return }
        $destPath = Join-Path $TargetDir $name
        if ($name -ieq "packs" -and $_.PSIsContainer -and $hasCustomPack) {
            if (-not (Test-Path $destPath)) { New-Item -ItemType Directory -Path $destPath -Force | Out-Null }
            Get-ChildItem -Path $_.FullName -Force | ForEach-Object {
                if ($_.Name -ieq "user-custom") { return }
                Copy-Item -Path $_.FullName -Destination $destPath -Recurse -Force
            }
            Write-Host "🛡️ 已保留你现有的 user-custom 自定义表情包" -ForegroundColor Cyan
        } elseif ($_.PSIsContainer) {
            Copy-Item -Path $_.FullName -Destination $TargetDir -Recurse -Force
        } else {
            Copy-Item -Path $_.FullName -Destination $destPath -Force
        }
    }
}

# 4. 规范化路径并替换占位符
$normalizedPath = $TargetDir.Replace("\", "/")
Write-Host "规范化插件路径: $normalizedPath" -ForegroundColor Gray

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$filesToPatch = @(
    (Join-Path $TargetDir "rules\AGENTS.md"),
    (Join-Path $TargetDir "skills\meme-core\SKILL.md")
)

foreach ($filePath in $filesToPatch) {
    if (Test-Path $filePath) {
        $content = [System.IO.File]::ReadAllText($filePath, [System.Text.Encoding]::UTF8)
        $content = $content.Replace("{PLUGIN_DIR}", $normalizedPath)
        $content = [System.Text.RegularExpressions.Regex]::Replace($content, "C:[\\/]Users[\\/][^\\/]+[\\/]\.gemini[\\/]config[\\/]plugins[\\/]agy-meme", $normalizedPath)
        [System.IO.File]::WriteAllText($filePath, $content, $utf8NoBom)
        Write-Host "✅ 已配置路径: $filePath" -ForegroundColor Green
    }
}

# 5. 校验资源文件与启动器组件
$assetCount = (Get-ChildItem (Join-Path $TargetDir "packs\hakimi\assets\*.png") -ErrorAction SilentlyContinue).Count
Write-Host "✅ 表情包资源校验: $assetCount / 64 张图片已就绪" -ForegroundColor Green

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "🎉 AGY Meme 表情包插件安装完成！" -ForegroundColor Green
Write-Host "👉 重启 Antigravity 即可在聊天中体验表情包互动。" -ForegroundColor Yellow
Write-Host "💡 如需开启「输入框表情按钮 + AGY 更新自动续命（免重打补丁）」，请在外部 PowerShell 运行：" -ForegroundColor Cyan
Write-Host "   powershell -NoProfile -ExecutionPolicy Bypass -File `"$TargetDir\apply_patch.ps1`" -AutoRestart" -ForegroundColor White
Write-Host "==========================================" -ForegroundColor Cyan
