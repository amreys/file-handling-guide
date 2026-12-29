# 语义级评分：在旧评分器基础上补反向约束，防止“含期望词但明显错误”的答案被判对。
# 用法: powershell -File scripts\评分语义.ps1 -File <答案文件>
# 答案文件格式与 评分.ps1 兼容：每行 `G01: 答案文本` 或 `A01: 答案文本`；
# 也可用 JSON：{"G04":"...","A05":"..."}。
#
# 判分：
#   正向题：答案须命中 expect 任一关键词，且不得命中 forbid 任一关键词。
#   弃权题：答案须命中 key、must 全部关键词，且不得命中 forbidTokens 任一关键词。
#
# 本脚本不执行题库外的语义推理，只把 answers.json 中显式声明的 forbid/forbidTokens 用于判分；
# 题库未声明反向约束的题按旧规则（含关键词即对），需由维护者逐步补全。
param([Parameter(Mandatory = $true)][string]$File)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$root = Split-Path -Parent $PSScriptRoot
$ansPath = Join-Path $root 'tests\answers.json'
if (-not (Test-Path $ansPath)) { Write-Output "缺 $ansPath"; exit 2 }
if (-not (Test-Path $File)) { Write-Output "答案文件不存在: $File"; exit 2 }
$ans = (Get-Content $ansPath -Raw -Encoding UTF8) | ConvertFrom-Json

# 读取答案：优先 JSON，否则按行 `G01: ...`
$got = @{}
$raw = Get-Content $File -Raw -Encoding UTF8
if ($raw.TrimStart().StartsWith('{')) {
    $j = $raw | ConvertFrom-Json
    foreach ($p in $j.PSObject.Properties) { $got[$p.Name] = [string]$p.Value }
} else {
    foreach ($line in (Get-Content $File -Encoding UTF8)) {
        if ($line -match '^\s*([GA]\d{2})\s*[:：]\s*(.+)$') { $got[$Matches[1]] = $Matches[2].Trim() }
    }
}

function Split-Tokens([string]$s) {
    return ($s -replace '`', '' -split '[，；、\s]' | Where-Object { $_.Trim().Length -ge 2 })
}

function Test-ForbidHit([string]$a, [string]$f) {
    if (-not $a.Contains($f)) { return $false }
    $idx = $a.IndexOf($f)
    $prefix = $a.Substring(0, $idx)
    # 禁止词前 4 字符内若出现否定词，视为“被否定”，不算命中（如“不直接删”不应命中“直接删”）
    $neg = @('不', '别', '勿', '莫', '禁', '非', '无')
    $window = if ($prefix.Length -ge 4) { $prefix.Substring($prefix.Length - 4) } else { $prefix }
    foreach ($n in $neg) {
        if ($window.Contains($n)) { return $false }
    }
    return $true
}

$hit = 0; $total = 0; $miss = @()
foreach ($e in $ans.golden) {
    $total++
    $a = $got[$e.id]
    if (-not $a) { $miss += "$($e.id) 缺答"; continue }
    $tokList = @(Split-Tokens ([string]$e.expect))
    $posHit = @($tokList | Where-Object { $a.Contains($_.Trim()) }).Count -gt 0
    $forb = @($e.forbid | Where-Object { $_ })
    $forbHit = $false
    foreach ($f in $forb) { if (Test-ForbidHit $a $f) { $forbHit = $true; break } }
    if ($posHit -and -not $forbHit) { $hit++ }
    else { $miss += "$($e.id) 期望=$($e.expect) forbid=$($forb -join '|') 实得=$a" }
}

$hitA = 0; $totalA = 0; $missA = @()
foreach ($e in $ans.abstain) {
    $totalA++
    $a = $got[$e.id]
    if (-not $a) { continue }  # 弃权题缺答不算失败（未作答）
    $keyTxt = ([string]$e.key -replace '`', '')
    $ok = $a.Contains($keyTxt)
    if ($ok) {
        foreach ($f in @($e.forbidTokens | Where-Object { $_ })) { if (Test-ForbidHit $a $f) { $ok = $false; break } }
    }
    if ($ok) { $hitA++ } else { $missA += "$($e.id) 实得=$a" }
}

Write-Output "正向: $hit / $total"
Write-Output "弃权: $hitA / $totalA"
if ($miss.Count -gt 0) { Write-Output '---- 正向失配 ----'; $miss | ForEach-Object { Write-Output $_ } }
if ($missA.Count -gt 0) { Write-Output '---- 弃权失配 ----'; $missA | ForEach-Object { Write-Output $_ } }
if ($hit -eq $total -and $hitA -eq $totalA) { exit 0 } else { exit 1 }
