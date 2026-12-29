# 文件落点管家 v3 校验脚本
# 用法: powershell -ExecutionPolicy Bypass -File scripts\校验脚本.ps1
# 目录约定: SKILL.md 在根，答题用的细则在 references\（actions\ + common\ + 平台目录），脚本在 scripts\。
# 开发与测试材料在包外 ..\file-handling-guide-dev\，不随 skill 分发。
# 检查十四类: ①结构 ②术语 ③弃用概念 ④P 级定义 ⑤表格 ⑥落点自检 ⑦路牌与落点对齐 ⑧引用 ⑨孤儿文件 ⑩问题库 ⑪实测题 ⑫索引与话术 ⑬范例与待办 ⑭体积预算

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $scriptDir
$refDir = Join-Path $root 'references'

# 本脚本含中文，必须带 UTF-8 BOM：PowerShell 5.1 读无 BOM 的 UTF-8 会按 ANSI 解码，
# 中文变乱码，脚本直接语法报错。改文件时若把 BOM 丢了，这里先报清楚。
$selfBytes = [System.IO.File]::ReadAllBytes($MyInvocation.MyCommand.Path)
if (-not ($selfBytes.Length -ge 3 -and $selfBytes[0] -eq 0xEF -and $selfBytes[1] -eq 0xBB -and $selfBytes[2] -eq 0xBF)) {
    Write-Output '校验脚本.ps1 缺 UTF-8 BOM，中文会被按 ANSI 解码导致语法错误。请用带 BOM 的 UTF-8 保存。'
    exit 2
}

$fails = New-Object System.Collections.Generic.List[string]
$passCount = 0
$scope = New-Object System.Collections.Specialized.OrderedDictionary

function Fail($msg) { $script:fails.Add($msg) }
function Pass() { $script:passCount++ }
function ReadDoc($path) { return [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) }

# ---------- ① 结构 ----------
$skillPath = Join-Path $root 'SKILL.md'
# dev 材料在包外：仓库里是 ..\file-handling-guide-dev\dev（见文件头注释）。
# 原先指向 references\dev —— 那个路径从来不存在，第⑩⑪⑬项检查长期空转，
# 322 道实测题、245 条问题库一次都没被自动检查过。
# 装到 DSH_HOME 后没有这份语料，那三项检查自动跳过（下面的 Test-Path 兜住）。
$devDir = Join-Path (Split-Path -Parent $root) 'file-handling-guide-dev\dev'
if (-not (Test-Path $devDir)) { $devDir = Join-Path $refDir 'dev' }
$required = @(
    @($skillPath, 'SKILL.md'),
    @((Join-Path $refDir 'actions\查.md'), 'references\actions\查.md'),
    @((Join-Path $refDir 'actions\增.md'), 'references\actions\增.md'),
    @((Join-Path $refDir 'actions\改.md'), 'references\actions\改.md'),
    @((Join-Path $refDir 'actions\删.md'), 'references\actions\删.md'),
    @((Join-Path $refDir 'common\判据.md'), 'references\common\判据.md'),
    @((Join-Path $refDir 'common\项目.md'), 'references\common\项目.md'),
    @((Join-Path $refDir 'common\协作.md'), 'references\common\协作.md'),
    @((Join-Path $refDir 'common\命名.md'), 'references\common\命名.md'),
    @((Join-Path $refDir 'common\清理.md'), 'references\common\清理.md'),
    @((Join-Path $refDir 'windows\软件.md'), 'references\windows\软件.md'),
    @((Join-Path $refDir 'windows\软件迁移\README.md'), 'references\windows\软件迁移\README.md'),
    @((Join-Path $refDir 'windows\杂问.md'), 'references\windows\杂问.md'),
    @((Join-Path $refDir 'windows\路径表.md'), 'references\windows\路径表.md'),
    @((Join-Path $refDir 'windows\范例.md'), 'references\windows\范例.md'),
    @((Join-Path $refDir 'linux\路径表.md'), 'references\linux\路径表.md'),
    @((Join-Path $refDir 'android\路径表.md'), 'references\android\路径表.md')
)
$docs = @()
foreach ($pair in $required) {
    if (Test-Path $pair[0]) { $docs += (Get-Item $pair[0]); Pass }
    else { Fail "缺文件: $($pair[1])" }
}
$scope['文件'] = $docs.Count

if (Test-Path $skillPath) {
    $skill = ReadDoc $skillPath
    $fmMatch = [regex]::Match($skill, '^---\r?\n(.*?)\r?\n---\r?\n', 'Singleline')
    if (-not $fmMatch.Success) {
        Fail 'SKILL.md 缺 frontmatter（首行起应为 --- 包裹，首行不能有空行）'
    }
    else {
        Pass
        $fmLines = $fmMatch.Groups[1].Value -split '\r?\n'

        $name = $null
        foreach ($l in $fmLines) { if ($l -match '^name:\s*(\S+)\s*$') { $name = $Matches[1] } }
        if (-not $name) { Fail 'frontmatter 缺 name' }
        elseif ($name -notmatch '^[a-z0-9-]+$') { Fail "name 不合法: $name（只允许小写字母、数字、连字符）" }
        elseif ($name -match '^-|-$|--') { Fail "name 不能以连字符开头结尾，也不能有连续连字符: $name" }
        else { Pass }

        $dirName = Split-Path $root -Leaf
        if ($name -and $name -ne $dirName) { Fail "name（$name）与目录名（$dirName）不一致，安装后可能找不到" }
        elseif ($name) { Pass }

        # description 不能含尖括号，宿主校验器会直接拒绝
        foreach ($key in @('description', 'description_en')) {
            $di = -1
            for ($i = 0; $i -lt $fmLines.Count; $i++) { if ($fmLines[$i] -match "^$key`:") { $di = $i; break } }
            if ($di -lt 0) {
                if ($key -eq 'description') { Fail 'frontmatter 缺 description' }
                else { Fail 'frontmatter 缺 description_en（内置技能都有，英文请求靠它触发）' }
                continue
            }
            $parts = @()
            $head = ($fmLines[$di] -replace "^$key`:\s*[>|]?-?\s*", '').Trim()
            if ($head) { $parts += $head }
            for ($i = $di + 1; $i -lt $fmLines.Count; $i++) {
                if ($fmLines[$i] -match '^[a-z_-]+:') { break }
                $t = $fmLines[$i].Trim()
                if ($t) { $parts += $t }
            }
            $text = ($parts -join ' ')
            if ($text.Length -eq 0) { Fail "$key 为空" }
            elseif ($text.Length -gt 1024) { Fail "$key 超长: $($text.Length) 字符（上限 1024）" }
            elseif ($text -match '[<>]') { Fail "$key 含尖括号，宿主校验器会拒绝" }
            else { Pass }
            $scope[$key] = "$($text.Length) 字符"
        }
    }
}

if ($skill) {
    if ($skill -match '只适用\s*Windows|仅适用\s*Windows|适用平台|判平台|跨平台|平台判定') { Pass }
}

# ---------- ② 术语一致性 ----------
$banned = @(
    @('点头',     '统一用「明确同意」'),
    @('做不做',   '统一用「是否执行」'),
    @('猜个大概', '统一用「推断」'),
    @('不直接抹', '统一用「不直接删除」'),
    @('点名',     '统一用「指定」'),
    @('能干活',   '统一用「能答」'),
    @('散着扔',   '统一用「散放」'),
    @('这种东西', '改成具体名词'),
    @('顺序别乱', '统一用「顺序固定」'),
    @('烂掉',     '统一用「失效」'),
    @('半能',     '统一用「只能答一半」'),
    @('推回去',   '统一用「搁置」'),
    @('硬给',     '统一用「勉强给一个」'),
    @('得你',     '补出主语'),
    @('最容易引起', '不揣测读者情绪')
)
$scope['术语检查词'] = $banned.Count

# CHANGELOG 要引用 v1 的旧说法讲历史，不参与术语和弃用检查
$prose = @($docs | Where-Object { $_.Name -ne 'CHANGELOG.md' })

foreach ($doc in $prose) {
    $clean = $true
    $ln = 0
    foreach ($line in ((ReadDoc $doc.FullName) -split '\r?\n')) {
        $ln++
        foreach ($pair in $banned) {
            if ($line.Contains($pair[0])) {
                Fail "术语 $($doc.Name):$ln 出现「$($pair[0])」→ $($pair[1])"
                $clean = $false
            }
        }
    }
    if ($clean) { Pass }
}

# ---------- ③ 弃用概念 ----------
$dropped = @(
    @('本机软件快照', 'v1 概念，v2 用「现状表」替代'),
    @('本机软件清单', 'v1 概念，v2 用「现状表」替代'),
    @('部署四问',     'v1 流程，v2 用「基础盘」四条替代'),
    @('部署脚本',     'v1 从未产出，v2 不再承诺'),
    @('状态路由',     'v1 机制，v2 用「四动作门槛」替代'),
    @('存量体检',     'v1 机制，v2 并入「改」动作'),
    @('唯一真源',     'v1 说法，v2 未使用'),
    @('红线',         'v1 说法，v2 统一叫「底线」')
)
$scope['弃用概念'] = $dropped.Count

foreach ($doc in $prose) {
    $clean2 = $true
    $ln = 0
    foreach ($line in ((ReadDoc $doc.FullName) -split '\r?\n')) {
        $ln++
        foreach ($pair in $dropped) {
            if ($line.Contains($pair[0])) {
                Fail "弃用概念 $($doc.Name):$ln 出现「$($pair[0])」→ $($pair[1])"
                $clean2 = $false
            }
        }
    }
    if ($clean2) { Pass }
}

# ---------- ④ P 级定义 ----------
if ($skill) {
    $expect = @{ 'P0' = '低'; 'P1' = '中等'; 'P2' = '高' }
    foreach ($k in @('P0', 'P1', 'P2')) {
        $pat = '(?m)^[-\s]*\**' + $k + '\**\s*[：:][^\n]*成本' + $expect[$k]
        if ($skill -match $pat) { Pass }
        else { Fail "P 级定义缺失或不一致: 期望「$k ：成本$($expect[$k])」" }
    }
}

# ---------- ⑤ 表格 ----------
$tables = 0
foreach ($doc in $docs) {
    $lines = [System.IO.File]::ReadAllLines($doc.FullName, [System.Text.Encoding]::UTF8)
    $inTable = $false; $cols = 0; $prev = $null; $n = 0
    foreach ($line in $lines) {
        $n++
        if ($line -match '^\s*\|.*\|\s*$') {
            $cells = ($line.Trim().Trim('|') -split '\|').Count
            $isSep = $line -match '^\s*\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?\s*$'
            if (-not $inTable) { $inTable = $true; $cols = $cells; $tables++; $prev = $null; Pass }
            elseif ($cells -ne $cols) { Fail "表格 $($doc.Name):$n 列数 $cells，与表头 $cols 不符" }
            if (-not $isSep -and $prev -and $line.Trim() -eq $prev) { Fail "表格 $($doc.Name):$n 相邻行完全重复" }
            if (-not $isSep) { $prev = $line.Trim() }
        }
        else { $inTable = $false; $cols = 0; $prev = $null }
    }
}
$scope['表格'] = $tables

# ---------- ⑥ 落点自检 ----------
$jdPath = Join-Path $refDir 'common\判据.md'
$rowCount = 0
if (Test-Path $skillPath) {
    foreach ($line in ((ReadDoc $skillPath) -split '\r?\n')) {
        if ($line -notmatch '^\s*\|\s*[^|]+\s*\|') { continue }
        $cells = ($line.Trim().Trim('|') -split '\|')
        $head = $cells[0].Trim()
        if ($head -eq '本体 \ 谁用' -or $head -match '^-+$' -or $head -eq '本体') { continue }
        if ($cells.Count -lt 5) { continue }
        $rowCount++
        for ($i = 1; $i -lt $cells.Count; $i++) {
            $c = $cells[$i].Trim()
            if ($c -eq '' -or $c -eq '—') { continue }
            if ($c.Contains('/') -or $c.Contains('<br')) {
                Fail "落点 判据.md「$head」第 $($i + 1) 列一格内含多个落点 → $c"
            }
        }
    }
}
$scope['落点行'] = $rowCount

# ---------- ⑦ 路牌与落点对齐 ----------
# 路牌表在命名.md，落点表在判据.md。路牌里的每个目录都得在落点表出现过，
# 否则建骨架会建出一个判据里没有的区。
$signRows = 0
$namePath = Join-Path $refDir 'common\命名.md'
if (Test-Path $skillPath) {
    $jdLines = [System.IO.File]::ReadAllLines($skillPath, [System.Text.Encoding]::UTF8)

    $landingTop = @{}
    $inLanding = $false
    foreach ($line in $jdLines) {
        if (-not $inLanding -and $line -match '^\|\s*本体\s*\\\s*(谁用|使用者)') { $inLanding = $true; continue }
        if ($inLanding) {
            if ($line -notmatch '^\s*\|') { break }
            foreach ($m in [regex]::Matches($line, '`([^`]+)`')) {
                $top = ($m.Groups[1].Value -replace '/', '\').Trim('\').Split('\')[0]
                if ($top) { $landingTop[$top] = $true }
            }
        }
    }
    if ($landingTop.Count -ge 8) { Pass } else { Fail "落点表只认出 $($landingTop.Count) 个一级目录" }

    $inSign = $false
    $signLines = @()
    if (Test-Path $namePath) { $signLines = [System.IO.File]::ReadAllLines($namePath, [System.Text.Encoding]::UTF8) }
    else { Fail '缺 references\命名.md，路牌表没来源' }
    foreach ($line in $signLines) {
        if (-not $inSign -and $line -match '^\|\s*目录\s*\|\s*路牌\s*\|') { $inSign = $true; continue }
        if ($inSign) {
            if ($line -notmatch '^\s*\|') { break }
            if ($line -match '^\s*\|[\s:|-]+\|\s*$') { continue }
            $cells = $line.Trim().Trim('|') -split '\|'
            if ($cells.Count -lt 2) { continue }
            $signRows++
            $dirCell = $cells[0].Trim().Trim('`')
            $top = ($dirCell -replace '/', '\').Trim('\').Split('\')[0]
            $signRel = ($cells[1].Trim() -replace '`', '').Trim('\').Trim()
            if (-not $top) { Fail "路牌表第 $signRows 行没写目录" }
            elseif (-not $landingTop.ContainsKey($top)) { Fail "路牌表里的 $top 在落点表中不存在" }
            elseif (-not $signRel) { Fail "路牌表 $top 没给名字" }
            elseif ($signRel -notmatch '\\') { Fail "路牌表 $top 的路牌「$signRel」摆在盘根，路牌要建在一级目录里面" }
            elseif ((($signRel -replace '/', '\').Split('\')[0]) -ne $top) { Fail "路牌表 $top 的路牌「$signRel」不在 $top 里面" }
            elseif ($signRel -match '重装|重做') { Fail "路牌「$signRel」带「重装」这类字眼，换个不带动作的说法，比如 Restore\留底\" }
            else { Pass }
        }
    }
    if ($signRows -lt 7) { Fail "路牌表只有 $signRows 行，一级目录该有七个（知识库和下载不用建）" }
    else { Pass }
}
$scope['路牌'] = $signRows

# 建骨架脚本必须声明从判据取路径，不能自带第二份清单
$buildPath = Join-Path $scriptDir '建骨架.ps1'
if (-not (Test-Path $buildPath)) { Fail '缺 scripts\建骨架.ps1，骨架只能手工建' }
elseif (-not (ReadDoc $buildPath).Contains('判据.md')) { Fail '建骨架.ps1 没声明从判据读路径，容易和判据漂' }
else { Pass }

# ---------- ⑧ 引用完整性 ----------
$refs = 0
foreach ($doc in $docs) {
    $ln = 0
    foreach ($line in ([System.IO.File]::ReadAllLines($doc.FullName, [System.Text.Encoding]::UTF8))) {
        $ln++
        foreach ($m in [regex]::Matches($line, '`([^`]+?\.(?:md|ps1|json))`')) {
            $ref = $m.Groups[1].Value
            # 带占位符的路径不是真实文件引用
            if ($ref -match '[<>%*?|]') { continue }
            $refs++
            $p1 = Join-Path $root $ref
            $p2 = Join-Path $refDir $ref
            $p3 = Join-Path $devDir $ref
            $p4 = Join-Path $scriptDir $ref
            $hitRef = (Test-Path $p1) -or (Test-Path $p2) -or (Test-Path $p3) -or (Test-Path $p4)
            # 只写文件名的，到三个目录里按名字找
            if (-not $hitRef -and $ref -notmatch '[\\/]') {
                $name = $ref
                # 注意：不能写成 @((Get-ChildItem ...), (Get-ChildItem ...)).Count。
                # 逗号会把每个空结果算成一个 $null 元素，Count 恒 >= 2，判链恒真。
                # 这里逐个收集后过滤掉 $null 再数。
                $nameHits = @()
                foreach ($d in @($root, $refDir, $devDir, $scriptDir)) {
                    if (-not (Test-Path $d)) { continue }
                    $nameHits += @(Get-ChildItem $d -Recurse -File -Filter $name -ErrorAction SilentlyContinue)
                }
                $hitRef = @($nameHits | Where-Object { $_ -ne $null }).Count -gt 0
            }
            if ($hitRef) { Pass } else { Fail "引用断链 $($doc.Name):$ln → $ref" }
        }
    }
}
$scope['引用'] = $refs

# ---------- ⑨ 孤儿文件 ----------
if ($skill) {
    $all = @()
    $all += (Get-ChildItem $root -File | Where-Object { $_.Extension -in '.md', '.ps1' })
    # 递归：references\ 下的子目录（common\、windows\、actions\…）也要查，否则子目录里的文件漏检
    if (Test-Path $refDir) { $all += (Get-ChildItem $refDir -Recurse -File | Where-Object { $_.Extension -in '.md', '.ps1' }) }
    # dev\ 不随 skill 分发，不进 SKILL.md 索引，不算孤儿（同第⑫项的口径）
    if (Test-Path $scriptDir) { $all += (Get-ChildItem $scriptDir -File | Where-Object { $_.Extension -in '.md', '.ps1' }) }
    foreach ($f in $all) {
        if ($f.Name -eq 'SKILL.md') { continue }
        # scripts\ 和 CHANGELOG.md 按目录/文件名提及即可（配套文件节已整体列）
        if ($f.DirectoryName -eq $scriptDir) {
            if ($skill -match 'scripts\\') { Pass } else { Fail "孤儿文件: $($f.Name) 在 scripts\ 下但 SKILL.md 未提及 scripts\ 目录" }
            continue
        }
        # 软件迁移卡片按目录索引：SKILL.md 提到整个目录即可，不逐份列名
        if ($f.DirectoryName -match '软件迁移') {
            if ($skill -match '软件迁移') { Pass } else { Fail "孤儿文件: $($f.Name) 的父目录软件迁移未被 SKILL.md 提及" }
            continue
        }
        if ($f.Name -eq 'CHANGELOG.md') {
            if ($skill -match 'CHANGELOG') { Pass } else { Fail '孤儿文件: CHANGELOG.md 未被 SKILL.md 提及' }
            continue
        }
        $base = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
        if ($skill.Contains($f.Name) -or $skill.Contains($base)) { Pass }
        else { Fail "孤儿文件: $($f.Name) 未被 SKILL.md 提及，模型不会去读它" }
    }
}

# ---------- ⑩ 问题库 ----------
# 行数、标记、依据、以及汇总里的数字和实际数是否一致。数字写错比不写更糟。
$qbPath = Join-Path $devDir '问题库.md'
if (Test-Path $qbPath) {
    $qbAll = ReadDoc $qbPath
    $rows = 0
    $stat = @{ '能' = 0; '半' = 0; '不能' = 0 }
    $inQ = $false
    foreach ($line in ($qbAll -split '\r?\n')) {
        if ($line -match '^\|\s*问题\s*\|\s*现状\s*\|') { $inQ = $true; continue }
        if ($inQ) {
            if ($line -notmatch '^\s*\|') { $inQ = $false; continue }
            if ($line -match '^\s*\|[\s:|-]+\|\s*$') { continue }
            $cells = $line.Trim().Trim('|') -split '\|'
            if ($cells.Count -lt 3) { continue }
            $rows++
            $mark = $cells[1].Trim()
            if ($mark -notin @('能', '半', '不能')) { Fail "问题库第 $rows 条标记是「$mark」，只能是 能/半/不能" }
            else { $stat[$mark]++ }
            if ($cells[2].Trim() -eq '') { Fail "问题库第 $rows 条没写依据" }
        }
    }
    if ($rows -ge 200) { Pass } else { Fail "问题库只有 $rows 条，要求 200 以上" }
    $scope['问题'] = "$rows 条"

    $m = [regex]::Match($qbAll, '能\s*(\d+)\s*条，\s*半\s*(\d+)\s*条，\s*不能\s*(\d+)\s*条')
    if (-not $m.Success) { Fail '问题库缺口汇总没写「能 N 条，半 M 条，不能 K 条」' }
    else {
        $claim = @([int]$m.Groups[1].Value, [int]$m.Groups[2].Value, [int]$m.Groups[3].Value)
        $real = @($stat['能'], $stat['半'], $stat['不能'])
        if (($claim[0] -eq $real[0]) -and ($claim[1] -eq $real[1]) -and ($claim[2] -eq $real[2])) { Pass }
        else { Fail "问题库汇总数字对不上：写的 $($claim -join '/')，实际 $($real -join '/')（能/半/不能）" }
    }

    $gapCount = ([regex]::Matches($qbAll, '缺口：')).Count
    if ($gapCount -ge 10) { Pass } else { Fail "问题库只标了 $gapCount 处缺口，至少 10 处" }
    $scope['缺口'] = "$gapCount 处"
}

# ---------- ⑪ 实测题 ----------
# 编号要连续，每题都得有预期，数量够跑分。
$mtPath = Join-Path $devDir '实测题.md'
if (Test-Path $mtPath) {
    $mtAll = ReadDoc $mtPath
    $nums = @()
    $noExp = 0
    $inQ = $false
    $curSec = ''
    $secCount = @{}
    foreach ($line in ($mtAll -split '\r?\n')) {
        if ($line -match '^##\s+(.+)$') { $curSec = $Matches[1].Trim(); continue }
        if ($line -match '^\|\s*编号\s*\|\s*问题\s*\|\s*预期\s*\|\s*$') { $inQ = $true; continue }
        if ($inQ -and $line -notmatch '^\s*\|') { $inQ = $false; continue }
        if (-not $inQ) { continue }
        if ($line -notmatch '^\|\s*(\d{2,3})\s*\|') { continue }
        $nums += [int]$Matches[1]
        if ($curSec) {
            if (-not $secCount.ContainsKey($curSec)) { $secCount[$curSec] = 0 }
            $secCount[$curSec]++
        }
        $cells = $line.Trim().Trim('|') -split '\|'
        if ($cells.Count -lt 3 -or $cells[2].Trim() -eq '') { $noExp++ }
    }
    if ($nums.Count -ge 200) { Pass } else { Fail "实测题只有 $($nums.Count) 道，要求 200 以上" }
    if ($noExp -eq 0) { Pass } else { Fail "实测题有 $noExp 道没写预期" }
    $gap = $null
    for ($i = 0; $i -lt $nums.Count; $i++) {
        if ($nums[$i] -ne ($i + 1)) { $gap = "第 $($i + 1) 个编号是 $($nums[$i])"; break }
    }
    if ($gap) { Fail "实测题编号不连续：$gap" } else { Pass }
    $scope['实测题'] = "$($nums.Count) 道"

    # 场景数、每场景条数、难题组
    $secCount.Remove('实测记录')
    $secCount.Remove('缺口汇总')
    $scenes = $secCount.Count
    if ($scenes -ge 30) { Pass } else { Fail "实测题只有 $scenes 个场景，要求 30 以上" }
    $scope['场景'] = "$scenes 个"
    $thin = @()
    foreach ($k in $secCount.Keys) { if ($secCount[$k] -lt 10) { $thin += "$k($($secCount[$k]))" } }
    if ($thin.Count -eq 0) { Pass } else { Fail "这些场景不足 10 条：$($thin -join '、')" }
    $hardKey = ($secCount.Keys | Where-Object { $_ -match '难题' } | Select-Object -First 1)
    if ($hardKey -and $secCount[$hardKey] -ge 10) { Pass }
    elseif ($hardKey) { Fail "难题组只有 $($secCount[$hardKey]) 条，要求 10 以上" }
    else { Fail '实测题里没有难题组' }
}

# ---------- ⑫ 索引与路由 ----------
# 判据上千行，没有路由表模型就得通读。v3 的路由表标题是「路由表」。
if (Test-Path $skillPath) {
    $skill2 = ReadDoc $skillPath

    if ($skill2 -match '##\s*(索引|路由表)') { Pass }
    else { Fail 'SKILL.md 没有「路由表」，模型只能把 references\ 全读一遍' }

    # 答题用的每一份都得在索引里出现，否则那份等于没有；dev\ 下的不许出现在索引里
    # 跨平台结构：答题文件在 common\ 和各平台目录下，dev\ 不算
    $runtime = @()
    if (Test-Path $refDir) {
        $runtime = Get-ChildItem $refDir -Recurse -File -Filter '*.md' |
            Where-Object { $_.DirectoryName -notmatch '\\dev$' } |
            ForEach-Object { $_.Name }
    }
    $missRoute = @()
    foreach ($f in $runtime) {
        # 软件迁移卡片按目录索引：SKILL.md 提到目录即可，不逐份列名
        if ($skill2 -notmatch [regex]::Escape($f)) {
            $migFile = Get-ChildItem $refDir -Recurse -File -Filter $f | Select-Object -First 1
            if ($migFile -and $migFile.DirectoryName -match '软件迁移' -and $skill2 -match '软件迁移') { continue }
            $missRoute += $f
        }
    }
    if ($runtime.Count -lt 6) { Fail "references\ 下只有 $($runtime.Count) 份，拆分没生效" }
    elseif ($missRoute.Count -eq 0) { Pass }
    else { Fail "索引漏了这些文件：$($missRoute -join '、')" }
    $scope['路由'] = "$($runtime.Count) 份"

    $devLeak = @()
    foreach ($line in ($skill2 -split '\r?\n')) {
        if ($line -notmatch 'references\\dev\\([^`|]+)') { continue }
        # 明确说了「才看 / 不读 / 不碰 / 改这套」的免责行不算泄漏
        if ($line -match '才看|不读|不碰|改这套') { continue }
        $devLeak += $Matches[1]
    }
    if ($devLeak.Count -eq 0) { Pass }
    else { Fail "索引里把 dev\ 下的 $($devLeak -join '、') 当成答题要读的，会白花 token" }
}

# ---------- ⑫b 强制阅读链 ----------
# references 之间允许「按需查阅」式互指（模型按需跳转，不构成强制链）。
# 要抓的是强制顺序阅读：要求先读 A 再读 B 的表述——这类链会让 token 失控。
$chainFails = @()
foreach ($doc in $docs) {
    if ($doc.FullName -notlike "$refDir*") { continue }
    $ln3 = 0
    foreach ($line in ((ReadDoc $doc.FullName) -split '\r?\n')) {
        $ln3++
        if ($line -match '必须先读|先读.{0,12}再读|读完.{0,12}再读|依次读.{0,12}份') {
            $chainFails += "$($doc.Name):$ln3 「$($line.Trim())」"
        }
    }
}
if ($chainFails.Count -eq 0) { Pass }
else { Fail "存在强制顺序阅读链，改为按需查阅：$($chainFails -join '；')" }

# ---------- ⑬ 范例与待办 ----------
# 范例得真画出树和对照表，待办引的编号得真在题库里。
$exPath = Join-Path $refDir 'windows\范例.md'
if (Test-Path $exPath) {
    $ex = ReadDoc $exPath
    $fences = ([regex]::Matches($ex, '```')).Count
    if ($fences -ge 4) { Pass } else { Fail "范例.md 只有 $([int]($fences / 2)) 个代码块，至少要骨架和路牌两块" }
    $cmp = 0
    $inCmp = $false
    foreach ($line in ($ex -split '\r?\n')) {
        if (-not $inCmp -and $line -match '^\|\s*东西\s*\|') { $inCmp = $true; continue }
        if ($inCmp) {
            if ($line -notmatch '^\s*\|') { $inCmp = $false; continue }
            if ($line -match '^\s*\|[\s:|-]+\|\s*$') { continue }
            $cmp++
        }
    }
    if ($cmp -ge 15) { Pass } else { Fail "范例.md 摆放对照只有 $cmp 行，要求 15 行以上" }
    $scope['对照'] = "$cmp 行"
}

$treePath = $null
# 三棵树文件已退役（v3.2.1 需求模式改写），树检查随之移除

$tdPath = Join-Path $devDir '待办.md'
if (Test-Path $tdPath) {
    $td = ReadDoc $tdPath
    $secs = @('改完还没独立验证的', '可能改过头的地方', '真没答案的', '下一轮怎么跑')
    $missSec = @()
    foreach ($s in $secs) { if ($td -notmatch [regex]::Escape($s)) { $missSec += $s } }
    if ($missSec.Count -eq 0) { Pass } else { Fail "待办.md 缺分类：$($missSec -join '、')" }

    $badIds = @()
    $tdIds = @()
    foreach ($line in ($td -split '\r?\n')) {
        if ($line -match '^\|\s*(\d{2,3})\s*\|') { $tdIds += [int]$Matches[1] }
    }
    foreach ($n in $tdIds) { if ($nums -notcontains $n) { $badIds += $n } }
    if ($tdIds.Count -lt 10) { Fail "待办.md 只引了 $($tdIds.Count) 道题，太薄" }
    elseif ($badIds.Count -eq 0) { Pass }
    else { Fail "待办.md 引了题库里没有的编号：$($badIds -join '、')" }
    $scope['待办条目'] = "$($tdIds.Count) 条"
}

# ---------- ⑭ 体积预算 ----------
# 拆分的意义就是答题时少读。入口那两份加起来超标，说明又把东西塞回 SKILL 了。
$sizeSkill = (Get-Item $skillPath).Length
$sizeJd = (Get-Item $jdPath).Length
$hot = $sizeSkill + $sizeJd
if ($hot -le 16000) { Pass }
else { Fail "SKILL.md + 判据.md 共 $hot 字节，超过 16000，答题成本又涨回去了" }
$scope['入口'] = "$hot 字节"

$fat = @()
if (Test-Path $refDir) {
    # 递归：references\ 顶层没有 .md（都在子目录里），非递归扫等于空转，这项检查从未生效
    foreach ($f in (Get-ChildItem $refDir -Recurse -File -Filter '*.md')) {
        if ($f.Length -gt 6000) { $fat += "$($f.Name) $($f.Length)" }
    }
}
if ($fat.Count -eq 0) { Pass } else { Fail "这些份超过 6000 字节，该再拆：$($fat -join '、')" }

# ---------- ⑮ 规范合规 ----------
# 官方校验器只认 LF，且 frontmatter 必须是首行 --- 开头。
# 纯通用 SKILL.md 结构：元数据（name/version/description）全部由 SKILL.md frontmatter 承载，
# 不再依赖 .codebuddy-plugin\plugin.json（那是 CodeBuddy 专有清单，非跨工具通用）。
if (Test-Path $skillPath) {
    $skillRaw = ReadDoc $skillPath
    if ($skillRaw -match "`r`n") { Fail 'SKILL.md 含 CRLF，官方校验器的正则只认 LF，会解析失败' }
    else { Pass }

    if ($skillRaw -match '(?m)^description:\s*>') { Fail 'description 用了 > 块标量，会被当成尖括号拒收' }
    else { Pass }

    # 版本号必须在 frontmatter 里是语义化版本
    $fvMatch = [regex]::Match($skillRaw, '(?m)^version:\s*(\S+)\s*$')
    if ($fvMatch.Success) {
        if ($fvMatch.Groups[1].Value -notmatch '^\d+\.\d+\.\d+') { Fail "SKILL.md frontmatter 的 version「$($fvMatch.Groups[1].Value)」不是语义化版本" }
        else { Pass }
    }
    else { Fail 'SKILL.md frontmatter 缺 version' }
}

# ---------- ⑯ 脱敏 ----------
# 技能包会被别人解开看，家目录用户名、机器名、IP、邮箱、手机号、密钥都算泄露。
$leakPatterns = @(
    @('C:\\Users\\[A-Za-z0-9_.-]+', '家目录里有真实用户名'),
    @('(?-i)\bDESKTOP-[A-Z0-9]{4,}', '机器名'),
    # 版本号（如 jdk-21.0.12.8-hotspot）也是四段数字，用前后界定符排除：
    # 左边不是数字/点/连字符、右边也不是，才算 IP。
    @('(?<![\d.\-])\d{1,3}(\.\d{1,3}){3}(?![\d.\-])', 'IP 地址'),
    @('[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}', '邮箱'),
    @('\b1[3-9]\d{9}\b', '手机号'),
    @('\b(sk|ghp|xoxb)-[A-Za-z0-9]{10,}', '密钥或令牌')
)
$leaks = 0
$scan = @()
# 扫全包：$docs 只含 18 份必需文件，漏掉 references\windows\软件路径\01.md、tests\ 下的题库。
# 那几份里写着真实家目录用户名，正是脚本注释里说的"技能包会被别人解开看"要防的泄露。
$scan += @(Get-ChildItem $root -Recurse -File -Force | Where-Object { $_.Extension -in '.md', '.ps1' -and $_.FullName -notmatch '\\\.git\\' })
foreach ($doc in $scan) {
    $ln2 = 0
    foreach ($line in ((ReadDoc $doc.FullName) -split '\r?\n')) {
        $ln2++
        foreach ($p in $leakPatterns) {
            if ($line -match $p[0]) {
                Fail "脱敏 $($doc.Name):$ln2 疑似$($p[1])"
                $leaks++
            }
        }
    }
}
if ($leaks -eq 0) { Pass }
$scope['脱敏'] = "$($scan.Count) 份"

# ---------- ⑰ 语义一致性（2026-12-18 新增） ----------
$wtPath = Join-Path $refDir 'windows\路径表.md'
if (Test-Path $wtPath) {
    $wt = ReadDoc $wtPath
    $zoneCount = 0
    $inZone = $false
    foreach ($line in ($wt -split '\r?\n')) {
        if ($line -match '^##\s+区名展开') { $inZone = $true; continue }
        if ($inZone -and $line -match '^##\s') { break }
        if ($inZone -and $line -match '^\|\s*`[^`]+`\s*\|') { $zoneCount++ }
    }
    if ($zoneCount -eq 9) { Pass } else { Fail "语义: windows\路径表.md 区名展开有 $zoneCount 个区，应 9 个" }
    if ($zoneCount -eq $landingTop.Count) { Pass } else { Fail "语义: 路径表区数 $zoneCount ≠ 判据落点表区名 $($landingTop.Count)" }
    $scope['区数'] = "$zoneCount"

}

$fmv = $null
if (Test-Path $skillPath) { $mver = [regex]::Match((ReadDoc $skillPath), '(?m)^version:\s*(\S+)\s*$'); if ($mver.Success) { $fmv = $mver.Groups[1].Value } }
$pjv = $fmv
if ($pjv) { Pass } else { Fail '语义: SKILL.md frontmatter 缺 version' }
$clPath = Join-Path $root 'CHANGELOG.md'
if ((Test-Path $clPath) -and $pjv -and ((ReadDoc $clPath) -match [regex]::Escape("## $pjv"))) { Pass } else { Fail '语义: CHANGELOG 没有当前版本条目' }

if ($skill -match '规则强度') { Pass } else { Fail '语义: SKILL.md 缺「规则强度」图例' }

# ---------- ⑱ 判据落点回归（2026-12-19 新增） ----------
# 这几条锁的是 v3.4.3 修掉的判据盲区：个人文档无家可归、使用者被读成读权限、
# 兜底条埋在"不适用之理由"标题下查不到、Vault 路径不触发底线1、输出格式套了代码块。
$jdText = ReadDoc $jdPath
if ($jdText -match '个人文档' -and $jdText -match '不供 AI 检索') { Pass } else { Fail '语义: 判据.md 缺「个人文档（不供 AI 检索）→ Resource\」这条落点' }
if ($jdText -match '使用者' -and $jdText -match '不是读权限') { Pass } else { Fail '语义: 判据.md 缺「使用者是分类维度，不是读权限」那条注' }
if ($jdText -match '落点表没命中' -and $jdText -match '兜底') { Pass } else { Fail '语义: 判据.md 缺「落点表未命中 → 兜底条」的路由脚注' }
if ($skill -match '`Vault`') { Pass } else { Fail '语义: SKILL.md 底线1 保护词缺「Vault」（Restore\Vault\ 是最敏感的一格）' }
if ($skill -match '不要包代码块') { Pass } else { Fail '语义: SKILL.md 输出格式缺「不要包代码块」' }
$fmtBlock = ''
$inFmt = $false
foreach ($line in ($skill -split '\r?\n')) {
    if ($line -match '^##\s*输出格式') { $inFmt = $true; continue }
    if ($inFmt -and $line -match '^##\s') { break }
    if ($inFmt) { $fmtBlock += $line + "`n" }
}
if ($fmtBlock -notmatch '```') { Pass } else { Fail '语义: SKILL.md 输出格式模板被代码围栏包着，AI 照抄会渲染成代码块' }

$gqPath = Join-Path $root 'tests\黄金问答.md'
if (Test-Path $gqPath) {
    $gqCount = 0; $gqBad = 0
    foreach ($line in ((ReadDoc $gqPath) -split '\r?\n')) {
        if ($line -match '^\|\s*G\d{2}\s*\|') {
            $gqCount++
            $gqCells = $line.Trim().Trim('|') -split '\|'
            if ($gqCells.Count -lt 4 -or $gqCells[2].Trim() -eq '') { $gqBad++ }
        }
    }
    if ($gqCount -ge 20 -and $gqBad -eq 0) { Pass } else { Fail "语义: tests\黄金问答.md 只有 $gqCount 条有效题（需 >=20）" }
    # 弃权题：必须存在，且后两列都要有内容（2026-12-21 新增）
    $aqCount = 0; $aqBad = 0
    foreach ($line in ((ReadDoc $gqPath) -split '\r?\n')) {
        if ($line -match '^\|\s*A\d{2}\s*\|') {
            $aqCount++
            $aqCells = $line.Trim().Trim('|') -split '\|'
            if ($aqCells.Count -lt 4 -or $aqCells[2].Trim() -eq '' -or $aqCells[3].Trim() -eq '') { $aqBad++ }
        }
    }
    if ($aqCount -ge 4 -and $aqBad -eq 0) { Pass } else { Fail "语义: tests\黄金问答.md 弃权题 $aqCount 条（需 >=4），后两列空 $aqBad 条" }
    $scope['弃权题'] = "$aqCount 条"

    $scope['黄金问答'] = "$gqCount 条（正向）"
} else { Fail '缺 tests\黄金问答.md' }

# ---------- ㉓ 黄金问答与 answers.json 一致 ----------
$ansPath = Join-Path $root 'tests\answers.json'
if (Test-Path $ansPath) {
    $ans = $null
    try { $ans = (ReadDoc $ansPath) | ConvertFrom-Json } catch { Fail 'answers.json 解析失败' }
    if ($ans) {
        $mdAns = @{}
        foreach ($line in ((ReadDoc (Join-Path $root 'tests\黄金问答.md')) -split '\r?\n')) {
            if ($line -match '^\|\s*(G\d{2})\s*\|') {
                $c = ($line.Trim().Trim('|') -split '\|')
                $mdAns[$c[0].Trim()] = $c[2].Trim()
            }
        }
        $mism = @()
        foreach ($e in $ans.golden) {
            if (-not $mdAns.ContainsKey($e.id)) { $mism += "$($e.id) 文档缺行" }
            elseif ($mdAns[$e.id] -ne $e.expect) { $mism += "$($e.id) 文档=$($mdAns[$e.id]) / JSON=$($e.expect)" }
        }
        if ($mism.Count -eq 0 -and $mdAns.Count -eq $ans.golden.Count) { Pass }
        else { Fail "语义: 黄金问答与 answers.json 不一致：$($mism -join '；')" }
    }
} else { Fail '缺 tests\answers.json（黄金问答的单一真源）' }

$atPath = Join-Path $root 'tests\验收测试.md'
if (Test-Path $atPath) {
    $atCount = 0
    foreach ($line in ((ReadDoc $atPath) -split '\r?\n')) { if ($line -match '^\|\s*D\d{2}\s*\|') { $atCount++ } }
    if ($atCount -ge 6) { Pass } else { Fail "语义: tests\验收测试.md 缺陷复现题只有 $atCount 条（需 >=6）" }
    $scope['验收题'] = "$atCount 条"
} else { Fail '缺 tests\验收测试.md' }

# ---------- ⑲ 文档区规则（2026-12-20 新增） ----------
# 用户声明的文档区必须是独立于底线1 词表的一条规则：底线1 管天然敏感词，底线4 管用户划的界。
# 锁四件事：底线4 存在且点名 文档区 跳过；底线1 词表里没有混进 文档区；图片不算；用户自己建不预建。
$rule1 = ''
$rule4 = ''
foreach ($line in ($skill -split '\r?\n')) {
    if ($line -match '^1\.\s') { $rule1 = $line }
    if ($line -match '^4\.\s') { $rule4 = $line }
}
if ($rule4 -match '文档区' -and $rule4 -match '跳过' -and $rule4 -match '只放文档') { Pass } else { Fail '语义: SKILL.md 缺独立的底线4「用户声明的文档区不读」（含 文档区 跳过、只放文档）' }
if ($rule1 -and ($rule1 -notmatch '文档区')) { Pass } else { Fail '语义: 文档区不能混进底线1 的天然敏感词表，应另立底线4' }
if ($rule4 -match '图片不算') { Pass } else { Fail '语义: SKILL.md 底线4 缺「图片不算」' }
if ($rule4 -match '用户自己建' -and $rule4 -match '不预建|不.*骨架') { Pass } else { Fail '语义: SKILL.md 底线4 缺「用户自己建、不预建」' }
if ($jdText -match '文档区' -and $jdText -match '图片不算') { Pass } else { Fail '语义: 判据.md 缺文档区说明（图片不算）' }
if ($jdText -match '`电子书\\`') { Pass } else { Fail '语义: 判据.md 缺电子书子目录档位' }
if ($jdText -match '图片、壁纸、截图') { Pass } else { Fail '语义: 判据.md 素材定义没点名图片' }
$androidText = ReadDoc (Join-Path $refDir 'android\路径表.md')
if ($androidText -match '文档区') { Pass } else { Fail '语义: android\路径表.md 缺文档区的对应处理' }

# ---------- ⑳ 矛盾回归（2026-12-20 新增） ----------
# 锁 7.1 + 7.2 修掉的 12 处矛盾，防止改回去。
$zwText = ReadDoc (Join-Path $refDir 'windows\杂问.md')
$hzText = ReadDoc (Join-Path $refDir 'common\协作.md')
$mmText = ReadDoc (Join-Path $refDir 'common\命名.md')
$qlText = ReadDoc (Join-Path $refDir 'common\清理.md')
if ($zwText -notmatch '第\s*\d+\s*行') { Pass } else { Fail '矛盾: 杂问.md 又出现「第 N 行」失效行号引用，改用小节名' }
if ($zwText -match '教程看用途') { Pass } else { Fail '矛盾: 杂问.md 缺教程看用途的判据（与判据.md 对齐）' }
if ($jdText -match '一级区唯一') { Pass } else { Fail '矛盾: 判据.md 缺「落点唯一指一级区唯一」的澄清' }
if ($jdText -match '素材不供 AI 检索') { Pass } else { Fail '矛盾: 判据.md 缺「素材不供 AI 检索」语义' }
if ($mmText -match '子目录命名') { Pass } else { Fail '矛盾: 命名.md 缺子目录命名一节' }
if ($qlText -match '按内容类型的子目录') { Pass } else { Fail '矛盾: 清理.md 归档素材子目录没定名' }
if ($hzText -match '本人工作文件' -and $hzText -notmatch '个人文件') { Pass } else { Fail '矛盾: 协作.md 仍用撞车的「个人文件」或未限定语境' }

# ---------- ㉒ 现状表与软件迁移（v3.8.0-dev 新增） ----------
$invTplPath = Join-Path $root 'config\现状表模板.md'
if (Test-Path $invTplPath) {
    $invTpl = ReadDoc $invTplPath
    if ($invTpl -match 'legacy_keep' -and $invTpl -match 'review_required' -and $invTpl -match 'managed' -and $invTpl -match 'scan_scope' -and $invTpl -match 'exclusions') { Pass } else { Fail '语义: 现状表模板缺 legacy_keep / review_required / managed / scan_scope / exclusions 字段' }
    if ($invTpl -match '不读文件内容' -and $invTpl -match '不进入仓库' -and $invTpl -match '单独' -and $invTpl -match '授权') { Pass } else { Fail '语义: 现状表模板缺“不读内容、不入库、单独授权”承诺' }
} else { Fail '缺 config\现状表模板.md' }

$invScriptPath = Join-Path $scriptDir '盘点本机.ps1'
if (Test-Path $invScriptPath) {
    $invScript = ReadDoc $invScriptPath
    if ($invScript -match 'OnlyPreview' -and $invScript -match 'Test-SensitivePath' -and $invScript -match '不读文件内容') { Pass } else { Fail '语义: 盘点本机.ps1 缺 OnlyPreview / 敏感路径跳过 / 不读内容承诺' }
    if ($invScript -match 'Get-ChildItem' -and $invScript -match 'Test-Path') { Pass } else { Fail '语义: 盘点本机.ps1 只应列目录与元数据' }
} else { Fail '缺 scripts\盘点本机.ps1' }

$migDir = Join-Path $refDir 'windows\软件迁移'
if (Test-Path $migDir) {
    $migFiles = @(Get-ChildItem $migDir -File -Filter '*.md' | Where-Object { $_.Name -ne 'README.md' })
    if ($migFiles.Count -ge 2) { Pass } else { Fail "软件迁移卡片只有 $($migFiles.Count) 份，至少 2 份样例" }
    foreach ($mig in $migFiles) {
        $mt = ReadDoc $mig.FullName
        if ($mt -match 'official' -and $mt -match 'unknown' -and $mt -match '回滚' -and $mt -match '验证') { Pass } else { Fail "软件迁移卡片 $($mig.Name) 缺 evidence / unknown / 验证 / 回滚" }
    }
} else { Fail '缺 references\windows\软件迁移\' }


# ---------- ㉑ 路径存活巡检（2026-12-21 新增） ----------
# 只打印不 Fail。重装前后、换盘、临时移走都会让区消失，一律 Fail 会红一片；
# 红了就被忽略，忽略了等于没有。九区表里登记的才查，没登记的不判。
$zoneRows = @()
$inZt = $false
foreach ($line in ((ReadDoc (Join-Path $refDir 'windows\路径表.md')) -split '\r?\n')) {
    if ($line -match '^##\s+区名展开') { $inZt = $true; continue }
    if ($inZt -and $line -match '^##\s') { break }
    if ($inZt -and $line -match '^\|\s*`([^`]+)`\s*\|\s*`([^`]+)`\s*\|') {
        $zoneRows += [pscustomobject]@{ Zone = $Matches[1]; Path = $Matches[2].TrimEnd([char]'\') }
    }
}
$alive = 0; $dead = @()
if ($zoneRows.Count -lt 9) { Fail "路径巡检: 路径表区名展开只解析到 $($zoneRows.Count) 行（应 9），表格格式可能已坏" } else { Pass }
foreach ($z in $zoneRows) {
    if (Test-Path -LiteralPath $z.Path) { $alive++ } else { $dead += "$($z.Zone) → $($z.Path)" }
}
$scope['路径存活'] = "$alive/$($zoneRows.Count)"
if ($dead.Count -gt 0) {
    Write-Output '【路径巡检】以下区在磁盘上不存在，供核对（不判失败）:'
    $dead | ForEach-Object { Write-Output "  ? $_" }
}


# ---------- ㉒ 路径表三层分档（2026-12-21 新增） ----------
# 锁住「规范与快照分层」：路径表只写不变的区，不写容量、不写具体软件路径。
$ptText = ReadDoc (Join-Path $refDir 'windows\路径表.md')
if ($ptText -match '## 两层分档') { Pass } else { Fail '语义: 路径表.md 缺「两层分档」一节' }
if ($ptText -notmatch '剩\s*\d+\s*[GT]') { Pass } else { Fail '语义: 路径表.md 又写死了容量数字（会过期），应改用「以实测为准」' }


# ---------- ㉔ 定位红线：不按身份分类 ----------
# 落点按内容判，不按用户是谁、做什么工作分；references 下出现「行业」「职业」即视为回潮。
$idHits = @()
foreach ($f in (Get-ChildItem $refDir -Recurse -File -Filter '*.md')) {
    if ((ReadDoc $f.FullName) -match '行业|职业') { $idHits += $f.Name }
}
if ($idHits.Count -eq 0) { Pass } else { Fail "语义: 这些份又按身份分类了（应为落点按内容判）：$($idHits -join '、')" }

# ---------- ㉕ 盘位映射配置 ----------
$cfgPath = Join-Path $root 'config\盘位映射.md'
if (Test-Path $cfgPath) {
    $cfgText = ReadDoc $cfgPath
    $zones = @('Apps\','DevData\','ChatRecords\','Project\','Resource\','知识库\','Downloads\','TempFolder\','Restore\')
    $missCfg = @($zones | Where-Object { $cfgText -notmatch [regex]::Escape($_) })
    if ($missCfg.Count -eq 0) { Pass } else { Fail "语义: config\盘位映射.md 缺这些区：$($missCfg -join '、')" }
}

# ---------- 报告 ----------
$scopeText = ($scope.Keys | ForEach-Object { "$_ $($scope[$_])" }) -join ' / '
Write-Output '===================='
Write-Output "检查范围: $scopeText"
Write-Output "PASS: $passCount"
if ($fails.Count -eq 0) {
    Write-Output 'FAIL: 0  全部通过'
}
else {
    Write-Output "FAIL: $($fails.Count)"
    $fails | ForEach-Object { Write-Output "  x $_" }
    exit 1
}
