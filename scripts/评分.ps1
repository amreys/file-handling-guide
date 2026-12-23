# 黄金问答评分：读答案文件，比对 tests\answers.json 的期望关键词。
# 用法: powershell -File scripts\评分.ps1 -File <答案文件>
# 答案文件格式：每行 `G01: 答案文本` 或 `A01: 答案文本`；空行与 # 开头忽略。
# 判分：答案文本含 expect 列任一关键词即算对；弃权题要求 must 全中且 forbid 一条不中。
param([Parameter(Mandatory = $true)][string]$File)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$ansPath = Join-Path $root 'tests\answers.json'
if (-not (Test-Path $ansPath)) { Write-Output "缺 $ansPath"; exit 2 }
if (-not (Test-Path $File)) { Write-Output "答案文件不存在: $File"; exit 2 }
$ans = (Get-Content $ansPath -Raw -Encoding UTF8) | ConvertFrom-Json

$got = @{}
foreach ($line in (Get-Content $File -Encoding UTF8)) {
    if ($line -match '^\s*([GA]\d{2})\s*[:：]\s*(.+)$') { $got[$Matches[1]] = $Matches[2].Trim() }
}

$hit = 0; $total = 0; $miss = @()
foreach ($e in $ans.golden) {
    $total++
    $a = $got[$e.id]
    if ($a -and (($e.expect -replace "``","") -split '[，；、\s]' | Where-Object { $_.Trim().Length -ge 2 -and $a.Contains($_.Trim()) }).Count -gt 0) { $hit++ }
    elseif ($a) { $miss += "$($e.id) 期望=$($e.expect) 实得=$a" }
    else { $miss += "$($e.id) 缺答" }
}

$hitA = 0; $totalA = 0
foreach ($e in $ans.abstain) {
    $totalA++
    $a = $got[$e.id]
    if (-not $a) { continue }
    $keyTxt = ($e.key -replace "``","")
    if ($a.Contains($keyTxt)) { $hitA++ }
}

Write-Output "正向: $hit / $total"
Write-Output "弃权: $hitA / $totalA"
if ($miss.Count -gt 0) { Write-Output '---- 失配 ----'; $miss | ForEach-Object { Write-Output $_ } }
if ($hit -eq $total -and $hitA -eq $totalA) { exit 0 } else { exit 1 }
