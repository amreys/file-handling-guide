# 版本兼容检查：比对两个 answers.json 存档，找出「改版后旧答案不再成立」的题。
# 用法: powershell -File scripts\兼容检查.ps1 -Old tests\版本存档\v3.6.1.json -New tests\answers.json
# 退出码: 0 = 只新增题（向后兼容）；1 = 有题被删或期望值被改（必须人工确认）
param(
    [Parameter(Mandatory = $true)][string]$Old,
    [Parameter(Mandatory = $true)][string]$New
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Old)) { Write-Output "旧存档不存在: $Old"; exit 2 }
if (-not (Test-Path $New)) { Write-Output "新存档不存在: $New"; exit 2 }

$o = (Get-Content $Old -Raw -Encoding UTF8) | ConvertFrom-Json
$n = (Get-Content $New -Raw -Encoding UTF8) | ConvertFrom-Json

function ToMap($arr, $field) {
    $m = @{}
    foreach ($e in $arr) { $m[$e.id] = $e.$field }
    return $m
}

$og = ToMap $o.golden 'expect'
$ng = ToMap $n.golden 'expect'
$oa = ToMap $o.abstain 'key'
$na = ToMap $n.abstain 'key'

$added = @(); $removed = @(); $changed = @()
foreach ($k in $ng.Keys) { if (-not $og.ContainsKey($k)) { $added += $k } }
foreach ($k in $og.Keys) { if (-not $ng.ContainsKey($k)) { $removed += "G:$k" } }
foreach ($k in $og.Keys) { if ($ng.ContainsKey($k) -and $ng[$k] -ne $og[$k]) { $changed += "G:$k 旧=$($og[$k]) 新=$($ng[$k])" } }

foreach ($k in $na.Keys) { if (-not $oa.ContainsKey($k)) { $added += "A:$k" } }
foreach ($k in $oa.Keys) { if (-not $na.ContainsKey($k)) { $removed += "A:$k" } }
foreach ($k in $oa.Keys) { if ($na.ContainsKey($k) -and $na[$k] -ne $oa[$k]) { $changed += "A:$k 旧=$($oa[$k]) 新=$($na[$k])" } }

Write-Output "新增: $($added.Count)  删除: $($removed.Count)  期望值变化: $($changed.Count)"
if ($added.Count -gt 0) { Write-Output '---- 新增（兼容）----'; $added | ForEach-Object { Write-Output $_ } }
if ($removed.Count -gt 0) { Write-Output '---- 删除（旧题没了）----'; $removed | ForEach-Object { Write-Output $_ } }
if ($changed.Count -gt 0) { Write-Output '---- 期望值变化（旧答案不再成立）----'; $changed | ForEach-Object { Write-Output $_ } }

if ($removed.Count -gt 0 -or $changed.Count -gt 0) { exit 1 } else { exit 0 }
