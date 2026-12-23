# 文件落点管家 建骨架脚本（Windows）
# 从 references\common\判据.md、references\windows\软件.md、references\common\命名.md
# 三份里读路径，在基础盘上建目录。
# 脚本里不写第二份路径清单，判据改了脚本跟着变，两边不会漂。
#
# 用法:
#   powershell -ExecutionPolicy Bypass -File scripts\建骨架.ps1              只打印计划，不动磁盘
#   powershell -ExecutionPolicy Bypass -File scripts\建骨架.ps1 -Apply       真建
#   powershell -ExecutionPolicy Bypass -File scripts\建骨架.ps1 -Apply -Signpost   连路牌一起建
#   powershell -ExecutionPolicy Bypass -File scripts\建骨架.ps1 -Drive E:    指定盘，跳过判断
#
# 只建判据里写死的那些，二级细分按需再建。已有目录跳过，不覆盖、不删除、不读任何文件内容。

param(
    [string]$Drive = '',
    [switch]$Apply,
    [switch]$Signpost
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $scriptDir
$refDir = Join-Path $root 'references'
$jdPath = Join-Path $refDir 'common\判据.md'
$softPath = Join-Path $refDir 'windows\软件.md'
$namePath = Join-Path $refDir 'common\命名.md'

foreach ($src in @(@($jdPath, '落点表'), @($softPath, '归类顺序'), @($namePath, '路牌表'))) {
    if (-not (Test-Path $src[0])) {
        Write-Output "找不到 references\windows\软件.md，归类顺序没来源，没法建。"
        exit 1
    }
}

$lines = [System.IO.File]::ReadAllLines($jdPath, [System.Text.Encoding]::UTF8)
$softLines = [System.IO.File]::ReadAllLines($softPath, [System.Text.Encoding]::UTF8)
$nameLines = [System.IO.File]::ReadAllLines($namePath, [System.Text.Encoding]::UTF8)

# 把判据里的写法统一成相对路径。占位符只留父目录，
# Apps\Portable\<名字-版本>\ 建出来是 Apps\Portable，具体版本按需再建。
function NormPath([string]$t) {
    $p = $t.Trim() -replace '/', '\'
    $lt = $p.IndexOf('<')
    if ($lt -ge 0) { $p = $p.Substring(0, $lt) }
    $p = $p.Trim('\').Trim()
    if ($p -match '\s') { return '' }
    return $p
}

function AddPath([System.Collections.Generic.List[string]]$bag, [string]$raw) {
    $p = NormPath $raw
    if ($p) { $bag.Add($p) }
}

$paths = New-Object System.Collections.Generic.List[string]

# ---------- 落点表 ----------
$landing = New-Object System.Collections.Generic.List[string]
$inLanding = $false
foreach ($line in $lines) {
    if (-not $inLanding -and $line -match '^\|\s*本体\s*\\\s*谁用') { $inLanding = $true; continue }
    if ($inLanding) {
        if ($line -notmatch '^\s*\|') { break }
        if ($line -match '^\s*\|[\s:|-]+\|\s*$') { continue }
        foreach ($m in [regex]::Matches($line, '`([^`]+)`')) { AddPath $landing $m.Groups[1].Value }
    }
}
if ($landing.Count -lt 10) {
    Write-Output "落点表只解析出 $($landing.Count) 个落点，正常十几个。表头或格式被改了，先看 references\common\判据.md。"
    exit 1
}
foreach ($p in $landing) { $paths.Add($p) }

# ---------- 归类顺序 ----------
$order = New-Object System.Collections.Generic.List[string]
$start = -1
for ($i = 0; $i -lt $softLines.Count; $i++) {
    if ($softLines[$i] -match '^##\s*软件归哪个子目录') { $start = $i; break }
}
if ($start -lt 0) {
    Write-Output '软件.md 里找不到「软件归哪个子目录」这一节，Apps 的八个子目录没来源。'
    exit 1
}
$inCode = $false
for ($i = $start; $i -lt $softLines.Count; $i++) {
    $l = $softLines[$i]
    if ($l -match '^\s*```') { $inCode = -not $inCode; continue }
    if ($inCode -and $l -match '→\s*([^\s]+)\s*$') { AddPath $order $Matches[1] }
}
if ($order.Count -lt 8) {
    Write-Output "归类顺序只解析出 $($order.Count) 条，正常十条。代码块格式被改了，先看 references\windows\软件.md。"
    exit 1
}
foreach ($p in $order) { $paths.Add($p) }

# ---------- 去重，浅的排前面 ----------
$seen = @{}
$dirs = @()
foreach ($p in $paths) {
    $k = $p.ToLowerInvariant()
    if ($seen.ContainsKey($k)) { continue }
    $seen[$k] = $true
    $dirs += $p
}
$dirs = $dirs | Sort-Object { ($_ -split '\\').Count }, { $_ }

# ---------- 路牌表 ----------
# 路牌建在一级目录里面，表里第二列写完整相对路径，比如 Apps\软件安装处\。
# 盘根不放：多摆一层中文会让人以为有两个区。
$signs = @()
$badSign = @()
$inSign = $false
foreach ($line in $nameLines) {
    if (-not $inSign -and $line -match '^\|\s*目录\s*\|\s*路牌\s*\|') { $inSign = $true; continue }
    if ($inSign) {
        if ($line -notmatch '^\s*\|') { break }
        if ($line -match '^\s*\|[\s:|-]+\|\s*$') { continue }
        $cells = $line.Trim().Trim('|') -split '\|'
        if ($cells.Count -lt 2) { continue }
        $rel = ($cells[1].Trim() -replace '`', '').Trim('\').Trim()
        if (-not $rel) { continue }
        if ($rel -notmatch '\\') { $badSign += $rel; continue }
        $signs += $rel
    }
}
if ($badSign.Count -gt 0) {
    Write-Output "路牌表里这几项不在子目录里：$($badSign -join '、')。路牌要建在一级目录里面，盘根不放。"
    exit 1
}

# ---------- 基础盘 ----------
$vols = @()
if (Get-Command Get-Volume -ErrorAction SilentlyContinue) {
    $vols = Get-Volume -ErrorAction SilentlyContinue |
        Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } |
        ForEach-Object {
            [pscustomobject]@{
                Letter = [string]$_.DriveLetter
                Root   = "$($_.DriveLetter):\"
                Free   = [double]$_.SizeRemaining
            }
        }
}
if ($vols.Count -eq 0) {
    $vols = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
        [pscustomobject]@{
            Letter = $_.DeviceID.TrimEnd(':')
            Root   = "$($_.DeviceID)\"
            Free   = [double]$_.FreeSpace
        }
    }
}
if ($vols.Count -eq 0) { Write-Output '没读到固定磁盘，无法判断基础盘。'; exit 1 }

$sysLetter = ($env:SystemDrive -replace ':', '').ToUpperInvariant()

$chosen = $null
$reason = ''

if ($Drive) {
    if ($Drive -match '^[A-Za-z]:?$') {
        $want = $Drive.TrimEnd('\', ':').ToUpperInvariant()
        $chosen = $vols | Where-Object { $_.Letter.ToUpperInvariant() -eq $want } | Select-Object -First 1
        if (-not $chosen) { Write-Output "指定的盘 $Drive 不是可用的固定磁盘。"; exit 1 }
        $reason = '命令行指定'
    }
    elseif ($Drive -match '^[A-Za-z]:\\') {
        # 完整路径，用来在别处先试一遍
        $chosen = [pscustomobject]@{ Letter = ''; Root = ($Drive.TrimEnd('\') + '\'); Free = -1 }
        $reason = '命令行指定路径'
    }
    else { Write-Output "-Drive 要么给盘符（D:），要么给完整路径（D:\Sandbox）。"; exit 1 }
}
else {
    $chosen = $vols | Where-Object {
        $r = $_.Root
        (Test-Path (Join-Path $r 'Apps')) -and (Test-Path (Join-Path $r 'DevData')) -and (Test-Path (Join-Path $r 'Project'))
    } | Select-Object -First 1
    if ($chosen) { $reason = '盘根已有 Apps、DevData、Project' }

    if (-not $chosen) {
        $chosen = $vols | Where-Object { $_.Letter.ToUpperInvariant() -ne $sysLetter } |
            Sort-Object Free -Descending | Select-Object -First 1
        if ($chosen) { $reason = '非系统盘里剩得最多' }
    }
    if (-not $chosen) {
        $chosen = $vols | Where-Object { $_.Letter.ToUpperInvariant() -eq $sysLetter } | Select-Object -First 1
        if ($chosen) { $reason = '只有系统盘可用，按最后一条兜底' }
    }
}
if (-not $chosen) { Write-Output '没选出基础盘。'; exit 1 }

$freeG = [math]::Round($chosen.Free / 1GB, 1)
Write-Output '===================='
if ($chosen.Free -lt 0) { Write-Output "目标: $($chosen.Root)  （$reason）" }
else { Write-Output "基础盘: $($chosen.Root)  （$reason，剩 $freeG G）" }
Write-Output "路径来源: 判据.md 落点表 + 软件.md 归类顺序 + 命名.md 路牌表"

# ---------- 计划 ----------
$plan = @()
foreach ($rel in $dirs) {
    $plan += [pscustomobject]@{ Path = (Join-Path $chosen.Root $rel); Exists = (Test-Path (Join-Path $chosen.Root $rel)) }
}
if ($Signpost) {
    if ($signs.Count -eq 0) {
        Write-Output '命名.md 里没读到路牌表，路牌不建。'
        exit 1
    }
    foreach ($n in $signs) {
        $plan += [pscustomobject]@{ Path = (Join-Path $chosen.Root $n); Exists = (Test-Path (Join-Path $chosen.Root $n)) }
    }
}

$todo = @($plan | Where-Object { -not $_.Exists })
$skip = @($plan | Where-Object { $_.Exists })

Write-Output ''
Write-Output "待建 $($todo.Count) 个，已有 $($skip.Count) 个:"
foreach ($p in $todo) { Write-Output "  + $($p.Path)" }
foreach ($p in $skip) { Write-Output "  = $($p.Path)" }

if (-not $Signpost -and $signs.Count -gt 0) {
    Write-Output ''
    Write-Output "路牌 $($signs.Count) 个没算进来。要建加 -Signpost。"
}

if (-not $Apply) {
    Write-Output ''
    Write-Output '只是计划，没动磁盘。要真建加 -Apply。'
    exit 0
}

# ---------- 执行 ----------
$made = 0
$hit = 0
$bad = 0
foreach ($p in $plan) {
    if ($p.Exists) { $hit++; continue }
    try {
        New-Item -ItemType Directory -Path $p.Path -Force | Out-Null
        $made++
    }
    catch {
        $bad++
        Write-Output "  x $($p.Path)  $($_.Exception.Message)"
    }
}

Write-Output ''
Write-Output "建了 $made 个，已有 $hit 个，失败 $bad 个。"
if ($bad -eq 0) {
    Write-Output '二级细分没建，用到了再建。'
}
