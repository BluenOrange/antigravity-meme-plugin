# Uninstall AGY Meme Preload Patch (兼容 app.asar 与自动恢复快捷方式)
param(
    [string]$AppDir,
    [switch]$AutoRestart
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
    Write-Warning "未检测到 Antigravity 安装目录。"
    exit 0
}

$resourcesDir = Join-Path $appDir "resources"
$legacyPreload = Join-Path $resourcesDir "app\dist\preload.js"
$legacyBackup = Join-Path $resourcesDir "app\dist\preload.js.backup_agymeme"
$asarPath = Join-Path $resourcesDir "app.asar"
$asarBackup = Join-Path $resourcesDir "app.asar.backup_agymeme"
$bannerMarker = "/* AGY Meme Composer Injector */"

if ($AutoRestart) {
    if (Test-IsAntigravityAncestor) {
        $selfPath = Join-Path (Get-UserHome) ".gemini\config\plugins\agy-meme\uninstall_patch.ps1"
        Write-Error ("❌ 当前脚本正运行在 Antigravity 子进程中，请勿执行 -AutoRestart！请在外部 PowerShell 中执行：`npowershell -NoProfile -ExecutionPolicy Bypass -File `"{0}`" -AppDir `"{1}`" -AutoRestart" -f $selfPath, $appDir)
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

if (Test-Path $legacyPreload) {
    $currentPreload = [System.IO.File]::ReadAllText($legacyPreload, [System.Text.Encoding]::UTF8)
    if ((Test-Path $legacyBackup) -and -not ([System.IO.File]::ReadAllText($legacyBackup, [System.Text.Encoding]::UTF8)).Contains($bannerMarker)) {
        Copy-Item -Path $legacyBackup -Destination $legacyPreload -Force
        Write-Host "✅ AGY Meme 输入框补丁已成功卸载并从备份恢复原始 preload.js。" -ForegroundColor Green
    } elseif ($currentPreload.Contains($bannerMarker)) {
        $cleanPreload = [System.Text.RegularExpressions.Regex]::Replace($currentPreload, "(?s)(?:\r?\n\r?\n)?/\* AGY Meme Composer Injector \*/.*$", "")
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($legacyPreload, $cleanPreload, $utf8NoBom)
        Write-Host "✅ AGY Meme 输入框补丁已从 preload.js 剥离卸载。" -ForegroundColor Green
    } else {
        Write-Host "ℹ️ 当前 preload.js 未包含 AGY Meme 补丁，无需卸载。" -ForegroundColor Gray
    }
} elseif (Test-Path $asarPath) {
    $patcherPath = Resolve-PluginFile "asar_patcher.js"
    if (-not $patcherPath) {
        Write-Error "未找到 asar_patcher.js，无法对 app.asar 执行卸载。"
        exit 1
    }

    $res = Invoke-AsarPatcher $appDir $patcherPath @{
        AGYM_MODE = "unpatch"
        AGYM_ASAR = $asarPath
        AGYM_BACKUP = $asarBackup
    }
    if ($res.ExitCode -ne 0) {
        $msg = if ($res.Stderr) { $res.Stderr } else { $res.Stdout }
        Write-Error $msg
        exit $res.ExitCode
    }

    $info = ($res.Stdout -split "`r?`n" | Select-Object -Last 1) | ConvertFrom-Json
    if ($info.status -eq "already_clean") {
        Write-Host ("ℹ️ 当前 app.asar ({0}) 未包含 AGY Meme 补丁，无需卸载。" -f $info.version) -ForegroundColor Gray
    } elseif ($info.status -eq "restored_backup") {
        Write-Host ("✅ AGY Meme 补丁已卸载，并从原版备份恢复 app.asar ({0})！" -f $info.version) -ForegroundColor Green
    } else {
        Write-Host ("✅ AGY Meme 补丁已从 app.asar ({0}) 中剥离卸载！" -f $info.version) -ForegroundColor Green
    }
} else {
    Write-Warning "未找到 Antigravity 的 app.asar 或 preload.js 备份文件。"
}

$launcherSetup = Resolve-PluginFile "launcher_setup.ps1"
if ($launcherSetup) {
    $uJson = & powershell -NoProfile -ExecutionPolicy Bypass -File $launcherSetup -Action "unregister" -PluginId "agy-meme" -AppDir $appDir
    if ($LASTEXITCODE -eq 0 -and $uJson) {
        try {
            $uObj = $uJson | ConvertFrom-Json
            if ($uObj.restoredShortcuts -and @($uObj.restoredShortcuts).Count -gt 0) {
                Write-Host ("🔓 已还原 {0} 个快捷方式为原版直连 Antigravity.exe。" -f @($uObj.restoredShortcuts).Count) -ForegroundColor Cyan
            }
        } catch {}
    }
}

if ($AutoRestart) {
    $exe = Join-Path $appDir "Antigravity.exe"
    if (Test-Path $exe) {
        Start-Process $exe
        Write-Host "🚀 已自动重启 Antigravity 客户端！" -ForegroundColor Cyan
    }
}
