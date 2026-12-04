# AGY Meme Preload Patcher (兼容 app.asar 与自动更新无感自愈启动器)
param(
    [string]$AppDir,
    [switch]$AutoRestart,
    [switch]$Verify,
    [switch]$ExpectPatched,
    [switch]$NoLauncher
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

function Get-UserHome {
    if ($env:USERPROFILE) { return $env:USERPROFILE }
    return $HOME
}

function Test-HasAntigravityResources([string]$Dir) {
    return ($Dir -and ((Test-Path (Join-Path $Dir "resources\app.asar")) -or (Test-Path (Join-Path $Dir "resources\app\dist\preload.js"))))
}

function Resolve-AntigravityDir([string]$ExplicitAppDir) {
    if ($ExplicitAppDir) {
        if (Test-HasAntigravityResources $ExplicitAppDir) { return $ExplicitAppDir }
        return $null
    }
    $candidates = @()
    if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA "Programs\antigravity") }
    if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles "Antigravity") }
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} "Antigravity") }
    $proc = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($proc -and $proc.Path) { $candidates += (Split-Path -Parent $proc.Path) }

    foreach ($dir in ($candidates | Where-Object { $_ } | Select-Object -Unique)) {
        if (Test-HasAntigravityResources $dir) { return $dir }
    }
    return $null
}

function Test-IsAntigravityAncestor {
    try {
        $cur = $PID
        for ($i = 0; $i -lt 16 -and $cur -gt 0; $i++) {
            $p = Get-CimInstance Win32_Process -Filter "ProcessId=$cur" -ErrorAction SilentlyContinue
            if (-not $p) { break }
            if ($p.ProcessId -ne $PID -and ($p.Name -ieq "Antigravity.exe" -or $p.Name -ieq "Antigravity")) {
                return $true
            }
            if (-not $p.ParentProcessId -or $p.ParentProcessId -eq $cur) { break }
            $cur = [int]$p.ParentProcessId
        }
    } catch {}
    return $false
}

function Resolve-PluginFile([string]$fileName) {
    $local = Join-Path $PSScriptRoot $fileName
    if (Test-Path $local) { return $local }
    $global = Join-Path (Get-UserHome) ".gemini\config\plugins\agy-meme\$fileName"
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
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()
    if (-not $proc.WaitForExit(30000)) {
        try { $proc.Kill() } catch {}
        throw "asar_patcher.js 执行超时"
    }
    return [PSCustomObject]@{
        ExitCode = $proc.ExitCode
        Stdout = $outTask.GetAwaiter().GetResult().Trim()
        Stderr = $errTask.GetAwaiter().GetResult().Trim()
    }
}

$appDir = Resolve-AntigravityDir $AppDir
if (-not $appDir) {
    Write-Warning "未检测到 Antigravity 安装目录，跳过 preload 补丁。"
    exit 0
}

$resourcesDir = Join-Path $appDir "resources"
$legacyPreload = Join-Path $resourcesDir "app\dist\preload.js"
$legacyBackup = Join-Path $resourcesDir "app\dist\preload.js.backup_agymeme"
$asarPath = Join-Path $resourcesDir "app.asar"
$asarBackup = Join-Path $resourcesDir "app.asar.backup_agymeme"
$bannerMarker = "/* AGY Meme Composer Injector */"

if ($Verify -or $ExpectPatched) {
    $launcherManifest = Join-Path (Get-UserHome) ".gemini\config\agy-launcher\manifest.json"
    $launcherReg = $false
    if (Test-Path -LiteralPath $launcherManifest) {
        try {
            $lm = ([System.IO.File]::ReadAllText($launcherManifest, [System.Text.Encoding]::UTF8)) | ConvertFrom-Json
            if ($lm.plugins -and ($lm.plugins.PSObject.Properties.Name -contains "agy-meme")) {
                $launcherReg = $true
            }
        } catch {}
    }

    if (Test-Path $legacyPreload) {
        $cur = [System.IO.File]::ReadAllText($legacyPreload, [System.Text.Encoding]::UTF8)
        $has = $cur.Contains($bannerMarker)
        if ($ExpectPatched -and -not $has) { throw "legacy preload.js 未包含 AGY Meme 补丁" }
        Write-Host ("ℹ️ Antigravity 目录: {0} (legacy) | 已注入 Meme: {1} | 更新自愈启动器: {2}" -f $appDir, $has, $launcherReg) -ForegroundColor Cyan
        exit 0
    }

    $patcherPath = Resolve-PluginFile "asar_patcher.js"
    if (-not $patcherPath) { throw "未找到 asar_patcher.js" }
    $envMap = @{ AGYM_MODE = "verify"; AGYM_ASAR = $asarPath }
    if ($ExpectPatched) { $envMap["AGYM_EXPECT"] = "1" }
    $res = Invoke-AsarPatcher $appDir $patcherPath $envMap
    if ($res.ExitCode -ne 0) {
        Write-Error $(if ($res.Stderr) { $res.Stderr } else { $res.Stdout })
        exit $res.ExitCode
    }
    Write-Host ("ℹ️ Antigravity 目录: {0} | 更新自愈启动器: {1}" -f $appDir, $launcherReg) -ForegroundColor Cyan
    Write-Output $res.Stdout
    exit 0
}

$injectorJsPath = Resolve-PluginFile "final_injector.js"
if (-not $injectorJsPath) {
    Write-Warning "未找到 final_injector.js，跳过补丁应用。"
    exit 0
}

if ($AutoRestart) {
    if (Test-IsAntigravityAncestor) {
        $selfPath = Join-Path (Get-UserHome) ".gemini\config\plugins\agy-meme\apply_patch.ps1"
        Write-Error ("❌ 当前脚本正运行在 Antigravity 子进程中，执行 -AutoRestart 会强行结束 Antigravity 导致脚本中断！请在外部 PowerShell 中执行：`npowershell -NoProfile -ExecutionPolicy Bypass -File `"{0}`" -AppDir `"{1}`" -AutoRestart" -f $selfPath, $appDir)
        exit 2
    }
    $running = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue
    if ($running) {
        Write-Host "⏳ 正在关闭运行中的 Antigravity 以释放 app.asar 锁..." -ForegroundColor Yellow
        Stop-Process -Name "Antigravity" -Force -ErrorAction SilentlyContinue
        $deadline = (Get-Date).AddSeconds(10)
        while ((Get-Date) -lt $deadline) {
            if (-not (Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue)) {
                if (-not (Test-Path $asarPath)) { break }
                try {
                    $fs = [System.IO.File]::Open($asarPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
                    $fs.Dispose()
                    break
                } catch {}
            }
            Start-Sleep -Milliseconds 250
        }
    }
}

$banner = "`r`n`r`n$bannerMarker`r`n"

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
    if ($AutoRestart) {
        $exe = Join-Path $appDir "Antigravity.exe"
        if (Test-Path $exe) { Start-Process $exe }
    }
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

    if (-not $NoLauncher) {
        $launcherSetup = Resolve-PluginFile "launcher_setup.ps1"
        if ($launcherSetup) {
            $pluginRoot = Split-Path -Parent $patcherPath
            $lJson = & powershell -NoProfile -ExecutionPolicy Bypass -File $launcherSetup -Action "register" -PluginId "agy-meme" -PluginDir $pluginRoot -AppDir $appDir
            if ($LASTEXITCODE -eq 0 -and $lJson) {
                try {
                    $lObj = $lJson | ConvertFrom-Json
                    $cnt = if ($lObj.hookedShortcuts) { @($lObj.hookedShortcuts).Count } else { 0 }
                    Write-Host ("🛡️ 已启用更新自愈启动器（关联 {0} 个桌面/开始菜单快捷方式，AGY 更新后下次打开将自动重打补丁）" -f $cnt) -ForegroundColor Cyan
                } catch {}
            } else {
                Write-Warning "注册更新自愈启动器时出现警告，但不影响主补丁使用。"
            }
        }
    }

    if ($AutoRestart) {
        $exe = Join-Path $appDir "Antigravity.exe"
        if (Test-Path $exe) {
            Start-Process $exe
            Write-Host "🚀 已自动重启 Antigravity 客户端！" -ForegroundColor Cyan
        }
    } else {
        Write-Host "👉 请完全重启 Antigravity 客户端以使新的 preload.js 生效。" -ForegroundColor Yellow
    }
    exit 0
}

Write-Warning "未检测到 Antigravity 的 app.asar 或 dist\preload.js ($resourcesDir)，跳过 preload 补丁。"
exit 0
