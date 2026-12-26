# 变异测试：每份 copy 改坏一处 → 该 copy 的 校验脚本.ps1 必须 FAIL。
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tmpBase = Join-Path ([System.IO.Path]::GetTempPath()) ('flgv3-mutation-' + [guid]::NewGuid().ToString('N'))

function Copy-Skill([string]$dest) {
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Get-ChildItem -LiteralPath $root -Recurse -File -Force | Where-Object { $_.FullName -notmatch '\\.git\\' } | ForEach-Object {
        $rel = $_.FullName.Substring($root.Length + 1)
        $to = Join-Path $dest $rel
        New-Item -ItemType Directory -Path (Split-Path -Parent $to) -Force | Out-Null
        Copy-Item -LiteralPath $_.FullName -Destination $to -Force
    }
}

# 当前版本号：从 SKILL.md frontmatter 读出来，版本号变了这条变异用例不用改
$skText = [System.IO.File]::ReadAllText((Join-Path $root 'SKILL.md'), [System.Text.Encoding]::UTF8)
$curVer = ([regex]::Match($skText, '(?m)^version:\s*(\S+)\s*$')).Groups[1].Value
if (-not $curVer) { Write-Output '读不到 SKILL.md frontmatter 的版本号'; exit 1 }

$cases = @(
    @{ Name = '路牌';     File = 'SKILL.md';                        Old = '`Restore\` |'; New = '`RestoreX\` |'; Expect = '路牌' },
    # 版本号从当前 SKILL.md frontmatter 读，不写死——写死的话每次升版本这条变异就废了。
    # 变异后 frontmatter 版本与 CHANGELOG 不符，靠「CHANGELOG 没有当前版本条目」这条被抓到。
    @{ Name = '版本';     File = 'SKILL.md';                     Old = "version: $curVer"; New = 'version: 0.0.0'; Expect = 'CHANGELOG 没有当前版本条目' },
    @{ Name = '规则强度'; File = 'SKILL.md';                      Old = '规则强度'; New = '强度'; Expect = '规则强度' },

    @{ Name = '黄金问答'; File = 'tests\黄金问答.md';             Old = '| G20 |'; New = '| G20x |'; Expect = '黄金问答' },
    @{ Name = '答案漂移'; File = 'tests\黄金问答.md';           Old = '| `Downloads\` |'; New = '| `DownloadsX\` |'; Expect = 'answers.json' },
    @{ Name = '个人文档'; File = 'references\common\判据.md';     Old = '个人文档'; New = '个人文件'; Expect = '个人文档' },
    @{ Name = '读权限';   File = 'references\common\判据.md';     Old = '使用者'; New = '使用方'; Expect = '使用者' },
    @{ Name = '文档区';   File = 'SKILL.md';                     Old = '路径含 `文档区` 的跳过并说明'; New = '路径含 `文档区` 的照常读取'; Expect = '底线4' },
    @{ Name = '图片不算'; File = 'SKILL.md';                     Old = '图片不算，仍按素材落'; New = '图片也算，按文档落'; Expect = '图片不算' },
    @{ Name = '电子书';   File = 'references\common\判据.md';     Old = '`电子书\`'; New = '`读物\`'; Expect = '电子书' },
    @{ Name = '文档区独立'; File = 'SKILL.md';                    Old = '`Vault` 的跳过并说明'; New = '`Vault`、`文档区` 的跳过并说明'; Expect = '另立底线4' },
    @{ Name = '弃权题';   File = 'tests\黄金问答.md';            Old = '| A0'; New = '| AX'; Expect = '弃权题' },
    @{ Name = '路径巡检'; File = 'references\windows\路径表.md'; Old = '## 区名展开'; New = '## 区名对照表'; Expect = '路径巡检' },
    @{ Name = '分档'; File = 'references\windows\路径表.md'; Old = '## 两层分档'; New = '## 分档'; Expect = '两层分档' }
)

$caught = 0
foreach ($c in $cases) {
    $copy = Join-Path $tmpBase ([guid]::NewGuid().ToString('N'))
    Copy-Skill $copy
    $target = Join-Path $copy $c.File
    $text = [System.IO.File]::ReadAllText($target, [System.Text.Encoding]::UTF8)
    $text = $text.Replace($c.Old, $c.New)
    [System.IO.File]::WriteAllText($target, $text, [System.Text.UTF8Encoding]::new($false))
    $out = & (Join-Path $copy 'scripts\校验脚本.ps1') 2>&1 | Out-String
    $code = $LASTEXITCODE
    if ($code -ne 0 -and $out -match [regex]::Escape($c.Expect)) {
        $caught++
        Write-Output "OK  $($c.Name) 被新校验抓到"
    } else {
        Write-Output "MISS $($c.Name)（exit=$code，未出现 $($c.Expect)）"
    }
    if (Test-Path $tmpBase) { Remove-Item -LiteralPath $tmpBase -Recurse -Force }
}
Write-Output "变异测试: $caught / $($cases.Count) 抓到"
if ($caught -ne $cases.Count) { exit 1 }
exit 0
