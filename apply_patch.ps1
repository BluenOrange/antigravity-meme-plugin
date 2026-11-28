# AGY Meme Preload Patcher (兼容 app.asar 与旧版解包目录)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

function Resolve-AntigravityDir {
    $candidates = @()
    if ($env:LOCALAPPDATA) {
        $candidates += (Join-Path $env:LOCALAPPDATA "Programs\antigravity")
    }
    $proc = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($proc -and $proc.Path) {
        $candidates += (Split-Path -Parent $proc.Path)
    }
    foreach ($dir in ($candidates | Select-Object -Unique)) {
        if ($dir -and (Test-Path (Join-Path $dir "resources"))) {
            return $dir
        }
    }
    return $null
}

function Resolve-PluginFile([string]$fileName) {
    $local = Join-Path $PSScriptRoot $fileName
    if (Test-Path $local) { return $local }
    $global = Join-Path $HOME ".gemini\config\plugins\agy-meme\$fileName"
    if (Test-Path $global) { return $global }
    return $null
}

function Invoke-AsarPatcher([string]$appDir, [string]$patcherPath, [hashtable]$envMap) {
    $antigravityExe = Join-Path $appDir "Antigravity.exe"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    if (Test-Path $antigravityExe) {
        $psi.FileName = $antigravityExe
        $psi.EnvironmentVariables["ELECTRON_RUN_AS_NODE"] = "1"
    } else {
        $psi.FileName = "node"
    }
    $psi.Arguments = "`"$patcherPath`""
    foreach ($kv in $envMap.GetEnumerator()) {
        $psi.EnvironmentVariables[$kv.Key] = $kv.Value
    }
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    return [PSCustomObject]@{
        ExitCode = $proc.ExitCode
        Stdout = $stdout.Trim()
        Stderr = $stderr.Trim()
    }
}

$appDir = Resolve-AntigravityDir
if (-not $appDir) {
    Write-Warning "未检测到 Antigravity 安装目录，跳过 preload 补丁。"
    exit 0
}

$injectorJsPath = Resolve-PluginFile "final_injector.js"
if (-not $injectorJsPath) {
    Write-Warning "未找到 final_injector.js，跳过补丁应用。"
    exit 0
}

$resourcesDir = Join-Path $appDir "resources"
$legacyPreload = Join-Path $resourcesDir "app\dist\preload.js"
$legacyBackup = Join-Path $resourcesDir "app\dist\preload.js.backup_agymeme"
$asarPath = Join-Path $resourcesDir "app.asar"
$asarBackup = Join-Path $resourcesDir "app.asar.backup_agymeme"

$bannerMarker = "/* AGY Meme Composer Injector */"
$banner = "`r`n`r`n$bannerMarker`r`n"

# Electron loads unpacked resources\app before app.asar when present
if (Test-Path $legacyPreload) {
    $currentPreload = [System.IO.File]::ReadAllText($legacyPreload, [System.Text.Encoding]::UTF8)
    if (-not $currentPreload.Contains($bannerMarker)) {
        Copy-Item -Path $legacyPreload -Destination $legacyBackup -Force
        $cleanPreload = $currentPreload
    } elseif ((Test-Path $legacyBackup) -and -not ([System.IO.File]::ReadAllText($legacyBackup, [System.Text.Encoding]::UTF8)).Contains($bannerMarker)) {
        $cleanPreload = [System.IO.File]::ReadAllText($legacyBackup, [System.Text.Encoding]::UTF8)
    } else {
        $cleanPreload = [System.Text.RegularExpressions.Regex]::Replace($currentPreload, "(?s)(?:\r?\n\r?\n)?/\* AGY Meme Composer Injector \*/.*$", "")
    }
    $injectorJs = [System.IO.File]::ReadAllText($injectorJsPath, [System.Text.Encoding]::UTF8)
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($legacyPreload, ($cleanPreload + $banner + $injectorJs), $utf8NoBom)
    Write-Host "✅ AGY Meme 输入框表情选择器补丁已应用 (解包 preload.js 模式)！重启 Antigravity 后生效。" -ForegroundColor Green
    exit 0
}

if (Test-Path $asarPath) {
    $patcherPath = Resolve-PluginFile "asar_patcher.js"
    if (-not $patcherPath) {
        Write-Error "未找到 asar_patcher.js，无法对 app.asar 执行补丁。"
        exit 1
    }

    $res = Invoke-AsarPatcher $appDir $patcherPath @{
        AGYM_MODE = "patch"
        AGYM_ASAR = $asarPath
        AGYM_BACKUP = $asarBackup
        AGYM_INJECTOR = $injectorJsPath
    }
    if ($res.ExitCode -ne 0) {
        $msg = if ($res.Stderr) { $res.Stderr } else { $res.Stdout }
        Write-Error $msg
        exit $res.ExitCode
    }

    $info = ($res.Stdout -split "`r?`n" | Select-Object -Last 1) | ConvertFrom-Json
    Write-Host "✅ AGY Meme 输入框表情选择器补丁已成功写入 app.asar！" -ForegroundColor Green
    Write-Host ("   版本: {0} | 备份: {1} | preload: {2} -> {3} 字节 | 归档文件数: {4}" -f $info.version, $info.backupAction, $info.cleanPreloadBytes, $info.patchedPreloadBytes, $info.packedCount) -ForegroundColor Gray
    Write-Host "👉 请完全重启 Antigravity 客户端以使新的 preload.js 生效。" -ForegroundColor Yellow
    exit 0
}

Write-Warning "未检测到 Antigravity 的 app.asar 或 dist\preload.js ($resourcesDir)，跳过 preload 补丁。"
exit 0
