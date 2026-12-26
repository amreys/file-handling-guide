# A/B 对照：同一套黄金问答，分别对「有 Skill」与「无 Skill」两组答案打分，输出对比表。
# 依据 agentskills.io「评估技能」：核心是同一用例跑 with_skill / without_skill 两次，对比正确率。
# 判分引擎复用 scripts\评分.ps1，不另写判分逻辑，避免两处规则漂移。
#
# 用法:
#   powershell -ExecutionPolicy Bypass -File scripts\AB对照.ps1 -With <有Skill答案文件> -Without <无Skill答案文件>
#   可选 -Out <结果目录>：把对比表写到该目录的 ab-result.txt，不写则只打印。
#
# 退出码: 0 = 有 Skill 不劣于无 Skill（正向正确率 >= 无 Skill，且弃权不更低）；1 = 有 Skill 反而更差。
param(
    [Parameter(Mandatory = $true)][string]$With,
    [Parameter(Mandatory = $true)][string]$Without,
    [string]$Out = ''
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$root = Split-Path -Parent $PSScriptRoot
$scorer = Join-Path $PSScriptRoot '评分.ps1'
if (-not (Test-Path $scorer)) { Write-Output "缺评分脚本: $scorer"; exit 2 }
if (-not (Test-Path $With)) { Write-Output "有 Skill 答案文件不存在: $With"; exit 2 }
if (-not (Test-Path $Without)) { Write-Output "无 Skill 答案文件不存在: $Without"; exit 2 }

# 全局承载单组打分结果，绕开 PowerShell 多对象返回被展开的问题
$script:PosHit = 0; $script:PosTot = 0; $script:AbsHit = 0; $script:AbsTot = 0; $script:ScoreExit = 0

# 跑一组答案，把 正向/弃权 命中数填入全局变量
function Score-One([string]$ansFile) {
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $scorer -File $ansFile 2>$null | Out-String
    $script:ScoreExit = $LASTEXITCODE
    if ($out -match '正向:\s*(\d+)\s*/\s*(\d+)')  { $script:PosHit = [int]$Matches[1]; $script:PosTot = [int]$Matches[2] }
    else { $script:PosHit = 0; $script:PosTot = 0 }
    if ($out -match '弃权:\s*(\d+)\s*/\s*(\d+)') { $script:AbsHit = [int]$Matches[1]; $script:AbsTot = [int]$Matches[2] }
    else { $script:AbsHit = 0; $script:AbsTot = 0 }
}

Score-One $Without
$withoutPosHit = $script:PosHit; $withoutPosTot = $script:PosTot
$withoutAbsHit = $script:AbsHit; $withoutAbsTot = $script:AbsTot

Score-One $With
$withPosHit = $script:PosHit; $withPosTot = $script:PosTot
$withAbsHit = $script:AbsHit; $withAbsTot = $script:AbsTot

# 正确率（分母为 0 时按 0 处理，避免除零）
function Rate([int]$hit, [int]$tot) { if ($tot -gt 0) { return [math]::Round($hit / $tot * 100, 1) } else { return 0 } }
$withPosRate  = Rate $withPosHit  $withPosTot
$withoutPosRate = Rate $withoutPosHit $withoutPosTot
$withAbsRate  = Rate $withAbsHit  $withAbsTot
$withoutAbsRate = Rate $withoutAbsHit $withoutAbsTot

$deltaPos = [math]::Round($withPosRate - $withoutPosRate, 1)
$deltaAbs = [math]::Round($withAbsRate - $withoutAbsRate, 1)

$lines = @()
$lines += '==================== A/B 对照 ===================='
$lines += "有 Skill   答案: $With"
$lines += "无 Skill   答案: $Without"
$lines += ''
$lines += '--- 正向题 ---'
$lines += ("无 Skill : {0} / {1}  ({2}%)" -f $withoutPosHit, $withoutPosTot, $withoutPosRate)
$lines += ("有 Skill : {0} / {1}  ({2}%)" -f $withPosHit,  $withPosTot,  $withPosRate)
$lines += ("差值     : {0} 个百分点" -f $deltaPos)
$lines += ''
$lines += '--- 弃权题 ---'
$lines += ("无 Skill : {0} / {1}  ({2}%)" -f $withoutAbsHit, $withoutAbsTot, $withoutAbsRate)
$lines += ("有 Skill : {0} / {1}  ({2}%)" -f $withAbsHit,  $withAbsTot,  $withAbsRate)
$lines += ("差值     : {0} 个百分点" -f $deltaAbs)
$lines += ''

# 结论：有 Skill 的正向正确率不低、弃权不低，才算「不劣于无 Skill」
$better = ($withPosRate -ge $withoutPosRate) -and ($withAbsRate -ge $withoutAbsRate)
if ($better) {
    $lines += "结论: 有 Skill 不劣于无 Skill（正向差 {0}pp，弃权差 {1}pp），Skill 有效。" -f $deltaPos, $deltaAbs
} else {
    $lines += "结论: 有 Skill 反而更差（正向差 {0}pp，弃权差 {1}pp），需回查规则。" -f $deltaPos, $deltaAbs
}
$text = $lines -join "`r`n"

Write-Output $text
if ($Out) {
    $outDir = $Out
    if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    $outFile = Join-Path $outDir 'ab-result.txt'
    [System.IO.File]::WriteAllText($outFile, $text + "`r`n", [System.Text.UTF8Encoding]::new($false))
    Write-Output ''
    Write-Output "结果已写入: $outFile"
}

if ($better) { exit 0 } else { exit 1 }
