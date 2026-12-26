param(
    [ValidateSet("run", "editor", "export")]
    [string]$Mode = "run",
    [switch]$SyncKra
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$GodotProjectDir = Join-Path $ProjectRoot "godot_project"
$ConfigFile = Join-Path $ProjectRoot "godot_path.txt"

function Find-GodotExe {
    # 1. 优先读取保存的路径
    if (Test-Path $ConfigFile) {
        $saved = (Get-Content -Path $ConfigFile -Raw -Encoding UTF8).Trim().Trim('"')
        if ($saved -and (Test-Path $saved)) {
            return $saved
        }
    }

    # 2. 检查环境变量 GODOT_BIN 或 PATH
    if ($env:GODOT_BIN -and (Test-Path $env:GODOT_BIN)) {
        return $env:GODOT_BIN
    }
    foreach ($cmdName in @("godot4", "godot", "godot.exe", "godot4.exe")) {
        $cmd = Get-Command $cmdName -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and (Test-Path $cmd.Source)) {
            return $cmd.Source
        }
    }

    # 3. 检查常见安装路径
    $searchDirs = @(
        "C:\Godot",
        "D:\Godot",
        "E:\Godot",
        "$env:ProgramFiles\Godot",
        "${env:ProgramFiles(x86)}\Godot",
        "${env:ProgramFiles(x86)}\Steam\steamapps\common\Godot Engine",
        "D:\SteamLibrary\steamapps\common\Godot Engine",
        "E:\SteamLibrary\steamapps\common\Godot Engine",
        "$env:USERPROFILE\scoop\apps\godot\current",
        "$env:USERPROFILE\Desktop",
        "$env:USERPROFILE\Downloads",
        "$env:LOCALAPPDATA\Programs\Godot"
    )

    $candidates = @()
    foreach ($dir in $searchDirs) {
        if (Test-Path $dir) {
            $found = Get-ChildItem -Path $dir -Filter "*Godot*.exe" -Recurse -Depth 2 -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notmatch "console" -and $_.Name -notmatch "unins" }
            if ($found) {
                $candidates += $found
            }
        }
    }

    if ($candidates.Count -gt 0) {
        # 优先选择包含 4 的最新版本
        $best = $candidates | Sort-Object @{Expression = { $_.Name -match "v?4\." }; Descending = $true }, LastWriteTime -Descending | Select-Object -First 1
        return $best.FullName
    }

    # 4. 弹出文件选择框让用户选一次
    Write-Host "未自动检测到 Godot 4 程序，请在弹出的窗口中选择你的 Godot_v4.x.exe ..." -ForegroundColor Yellow
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = "请选择你的 Godot 4 可执行文件 (例如 Godot_v4.3-stable_win64.exe)"
    $dialog.Filter = "Godot 可执行文件 (*.exe)|*.exe"
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        return $dialog.FileName
    }

    return $null
}

if ($SyncKra -or $Mode -eq "export") {
    Write-Host "仅导出待审文件，不修改游戏或启动 Godot。" -ForegroundColor Cyan
    python -X utf8 (Join-Path $ProjectRoot "tools\export_kra_to_godot.py")
    if ($LASTEXITCODE -ne 0) { throw "导出未完成。请检查错误信息，正式文件未替换。" }
    return
}

$GodotExe = Find-GodotExe
if (-not $GodotExe) {
    Write-Host "未选择 Godot 路径，已取消启动。" -ForegroundColor Red
    exit 1
}

# 保存路径，下次直接秒开
Set-Content -Path $ConfigFile -Value $GodotExe -Encoding UTF8
Write-Host "使用 Godot: $GodotExe" -ForegroundColor Green

$importedDir = Join-Path $GodotProjectDir ".godot\imported"
function Test-OpeningAssetNeedsImport($Source, $ProjectDir) {
    $target = Select-String -LiteralPath "$($Source.FullName).import" -Pattern '^path="res://(.+)"' -ErrorAction SilentlyContinue
    if (-not $target) { return $true }
    $cache = Get-Item -LiteralPath (Join-Path $ProjectDir $target.Matches[0].Groups[1].Value) -ErrorAction SilentlyContinue
    if (-not $cache) { return $true }
    if ($cache.LastWriteTimeUtc -ge $Source.LastWriteTimeUtc) { return $false }

    # 相同内容重新烘焙后 Godot 会保留原缓存时间。只对时间较新的源文件核对导入记录。
    $record = [IO.Path]::ChangeExtension($cache.FullName, '.md5')
    $digest = Select-String -LiteralPath $record -Pattern '^source_md5="([0-9a-f]{32})"' -ErrorAction SilentlyContinue
    if (-not $digest) { return $true }
    return (Get-FileHash -LiteralPath $Source.FullName -Algorithm MD5).Hash -ne $digest.Matches[0].Groups[1].Value
}

$portalNeedsImport = $false
if ($Mode -eq "run" -and (Test-Path $importedDir)) {
    foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "opening") -Recurse -Include *.png,*.wav) {
        if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
    }
    if (-not $portalNeedsImport -and (Test-Path (Join-Path $GodotProjectDir "title"))) {
        foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "title") -Recurse -Include *.png,*.wav,*.ogg,*.ttf) {
            if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
        }
    }
    if (-not $portalNeedsImport -and (Test-Path (Join-Path $GodotProjectDir "valley\music"))) {
        foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "valley\music") -Recurse -Include *.wav,*.ogg) {
            if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
        }
    }
    if (-not $portalNeedsImport) {
        foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "valley\steel") -Filter '*.png') {
            if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
        }
    }
    if (-not $portalNeedsImport -and (Test-Path (Join-Path $GodotProjectDir "valley\stitch"))) {
        foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "valley\stitch") -Recurse -Include *.wav) {
            if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
        }
    }
    if (-not $portalNeedsImport -and (Test-Path (Join-Path $GodotProjectDir "valley\sfx"))) {
        foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "valley\sfx") -Recurse -Include *.wav) {
            if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
        }
    }
    if (-not $portalNeedsImport -and (Test-Path (Join-Path $GodotProjectDir "valley\vfx"))) {
        foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "valley\vfx") -Recurse -Include *.png) {
            if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
        }
    }
    if (-not $portalNeedsImport -and (Test-Path (Join-Path $GodotProjectDir "valley\grove"))) {
        foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "valley\grove") -Recurse -Include *.glb) {
            if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
        }
    }
    if (-not $portalNeedsImport) {
        $dial = Get-Item -LiteralPath (Join-Path $GodotProjectDir "valley/life_dial.svg")
        $portalNeedsImport = Test-OpeningAssetNeedsImport $dial $GodotProjectDir
    }
    $portalTextures = @("grove_oak","elm","steps","slope","bridge","crag","briar")
    $portalTextures += 0..11 | ForEach-Object { "wolf/turn{0:D2}" -f $_ }
    foreach ($name in $portalTextures) {
        $source = Get-Item -LiteralPath (Join-Path $GodotProjectDir "valley/$name.png")
        if (Test-OpeningAssetNeedsImport $source $GodotProjectDir) { $portalNeedsImport = $true; break }
    }
}
if ($Mode -ne "editor" -and ($portalNeedsImport -or -not (Test-Path $importedDir))) {
    Write-Host "正在自动导入纹理资源（首次或同步后需要几秒）..." -ForegroundColor Cyan
    $importProcess = Start-Process -FilePath $GodotExe -ArgumentList @("--audio-driver", "Dummy", "--path", ('"' + $GodotProjectDir + '"'), "--import") -WindowStyle Hidden -PassThru -Wait
    if ($importProcess.ExitCode -ne 0) { throw "资源导入失败，请检查 Godot 输出。" }
}

$argsList = @("--path", ('"' + $GodotProjectDir + '"'))
if ($Mode -eq "editor") {
    $argsList += "--editor"
} else {
    $argsList += @("--windowed", "--resolution", "1280x720")
}
Start-Process -FilePath $GodotExe -ArgumentList $argsList
