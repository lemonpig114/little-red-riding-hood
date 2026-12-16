param(
    [ValidateSet("run", "editor", "study", "stitch", "chapter", "bend", "road", "pocket", "yard", "orchard", "valley", "ravine", "first", "listen", "dawn", "export")]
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
$yardNeedsImport = $Mode -in @("yard","chapter","pocket") -and
    (@(Get-ChildItem -Path $importedDir -Filter '*.ctex' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(linen|valley|kit|apple)\.png-' }).Count -lt 4)
$orchardNeedsImport = $Mode -eq "orchard" -and
    (@(Get-ChildItem -Path $importedDir -Filter '*.ctex' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(ochre|nocturne|valley)\.png-' }).Count -lt 3)
$pocketNeedsImport = $Mode -eq "pocket" -and
    (-not (Get-ChildItem -Path $importedDir -Filter 'grandma.png-*.ctex' -ErrorAction SilentlyContinue))
$listenNeedsImport = $Mode -eq "listen" -and
    (@(Get-ChildItem -Path $importedDir -Filter '*.ctex' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(stride|brake|talk)[0-9]{2}[.]png-' }).Count -lt 132)
$portalNeedsImport = $false
if ($Mode -eq "dawn") {
    foreach ($source in Get-ChildItem -Path (Join-Path $GodotProjectDir "opening") -Recurse -Include *.png,*.wav) {
        $target = Select-String -LiteralPath "$($source.FullName).import" -Pattern '^path="res://(.+)"' -ErrorAction SilentlyContinue
        if (-not $target) { $portalNeedsImport = $true; break }
        $cache = Get-Item -LiteralPath (Join-Path $GodotProjectDir $target.Matches[0].Groups[1].Value) -ErrorAction SilentlyContinue
        if (-not $cache -or $cache.LastWriteTimeUtc -lt $source.LastWriteTimeUtc) { $portalNeedsImport = $true; break }
    }
}
if ($Mode -in @("first","valley","ravine")) {
    $portalTextures = @("grove_oak","elm","steps","slope","bridge","crag","briar")
    $portalTextures += 0..11 | ForEach-Object { "wolf/turn{0:D2}" -f $_ }
    foreach ($name in $portalTextures) {
        $source = Get-Item -LiteralPath (Join-Path $GodotProjectDir "valley/$name.png")
        $target = Select-String -LiteralPath "$($source.FullName).import" -Pattern '^path="res://(.+\.ctex)"' -ErrorAction SilentlyContinue
        if (-not $target) { $portalNeedsImport = $true; break }
        $cache = Get-Item -LiteralPath (Join-Path $GodotProjectDir $target.Matches[0].Groups[1].Value) -ErrorAction SilentlyContinue
        if (-not $cache -or $cache.LastWriteTimeUtc -lt $source.LastWriteTimeUtc) { $portalNeedsImport = $true; break }
    }
}
if ($Mode -ne "editor" -and ($listenNeedsImport -or $portalNeedsImport -or $yardNeedsImport -or $orchardNeedsImport -or $pocketNeedsImport -or -not (Test-Path $importedDir))) {
    Write-Host "正在自动导入纹理资源（首次或同步后需要几秒）..." -ForegroundColor Cyan
    if ($Mode -in @("pocket","road","bend","valley","ravine","first","listen","dawn")) {
        # Godot 4.4 的无头渲染器在首次导入 GLB 预览图时无法读取纹理。
        $importProcess = Start-Process -FilePath $GodotExe -ArgumentList @("--audio-driver", "Dummy", "--path", ('"' + $GodotProjectDir + '"'), "--import") -WindowStyle Hidden -PassThru -Wait
        if ($importProcess.ExitCode -ne 0) { throw "资源导入失败，请检查 Godot 输出。" }
    } else {
        Start-Process -FilePath $GodotExe -ArgumentList @("--headless", "--path", $GodotProjectDir, "--import") -Wait -NoNewWindow
    }
}

$argsList = @("--path", $GodotProjectDir)
if ($Mode -eq "editor") {
    $argsList = @("-e", "--path", $GodotProjectDir)
    Write-Host "正在打开 Godot 编辑器..." -ForegroundColor Cyan
} elseif ($Mode -eq "dawn") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"'), "--windowed", "--resolution", "1280x720", "res://opening/dawn.tscn")
} elseif ($Mode -eq "orchard") {
    $argsList += @("--windowed", "--resolution", "1280x720", "res://orchard/orchard.tscn")
} elseif ($Mode -eq "yard") {
    $argsList += @("--windowed", "--resolution", "1280x720", "res://courtyard/yard.tscn")
    Write-Host "正在打开外婆的后院..." -ForegroundColor Cyan
} elseif ($Mode -eq "first") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"'), "--windowed", "--resolution", "1280x720", "res://valley/valley.tscn","--","first")
} elseif ($Mode -eq "listen") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"'), "--windowed", "--resolution", "1280x720", "res://valley/listen_preview.tscn")
} elseif ($Mode -eq "ravine") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"'), "--windowed", "--resolution", "1280x720", "res://valley/valley.tscn","--","preview")
} elseif ($Mode -eq "valley") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"'), "--windowed", "--resolution", "1280x720", "res://valley/valley.tscn")
} elseif ($Mode -eq "bend") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"'), "--windowed", "--resolution", "1280x720", "res://bend/crossing.tscn")
} elseif ($Mode -eq "road") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"'), "--windowed", "--resolution", "1280x720", "res://road/road.tscn")
} elseif ($Mode -eq "pocket") {
    $argsList = @("--path", ('"' + $GodotProjectDir + '"')) + @("--windowed", "--resolution", "1280x720", "res://silver_stitch/fable/story.tscn")
} elseif ($Mode -eq "chapter") {
    $argsList += @("--windowed", "--resolution", "1280x720", "res://silver_stitch/chapter.tscn")
} elseif ($Mode -eq "stitch") {
    $argsList += @("--windowed", "--resolution", "1280x720", "res://silver_stitch/silver_stitch.tscn")
    Write-Host "正在打开银绣与篱笆试片..." -ForegroundColor Cyan
} elseif ($Mode -eq "study") {
    $argsList += @("--windowed", "--resolution", "1280x720", "res://scenes/red_hood_study.tscn")
    Write-Host "正在打开小红帽美术对比..." -ForegroundColor Cyan
} else {
    Write-Host "正在启动小红帽测试场景..." -ForegroundColor Cyan
}

Start-Process -FilePath $GodotExe -ArgumentList $argsList
