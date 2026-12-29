# 本机现状盘点：按用户授权范围生成本机现状表。
# 只列目录与元数据，不读文件内容；不迁移、不删除、不修改任何文件。
#
# 用法:
#   powershell -ExecutionPolicy Bypass -File scripts\盘点本机.ps1 -Out <目标JSON> `
#     -Scope @('D:\Apps','D:\DevData') -Env @('APPDATA','LOCALAPPDATA') `
#     -Exclude @('D:\Resource\文档区') -OnlyPreview
#
# 默认 -OnlyPreview：只打印将要记录的范围、排除项与字段，不写文件。
# 首次执行需用户确认范围与保存位置；确认后去掉 -OnlyPreview。
param(
    [Parameter(Mandatory = $true)][string]$Out,
    [string[]]$Scope = @(),
    [string[]]$Env = @(),
    [string[]]$Exclude = @(),
    [switch]$OnlyPreview,
    [switch]$NoEnv
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$now = (Get-Date).ToString('o')

function Test-SensitivePath([string]$p) {
    $sensitive = @('personal', 'secret', '密', '私密', '私人', '备份', '他人', 'Vault', '文档区')
    foreach ($s in $sensitive) { if ($p -match [regex]::Escape($s)) { return $true } }
    return $false
}

function Test-Excluded([string]$p) {
    foreach ($e in $Exclude) {
        if ($p -and $e -and ($p -eq $e -or $p.StartsWith($e.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase))) { return $true }
    }
    return $false
}

$entries = @()

foreach ($root in $Scope) {
    $root = $root.TrimEnd('\')
    if (-not (Test-Path -LiteralPath $root)) { continue }
    if ((Test-SensitivePath $root) -or (Test-Excluded $root)) { continue }
    if ($OnlyPreview) {
        Write-Output ("预览: {0}" -f $root)
        continue
    }
    try {
        $items = Get-ChildItem -LiteralPath $root -Force -ErrorAction SilentlyContinue | Select-Object FullName, Name, PSIsContainer, Length, LastWriteTime
        foreach ($it in $items) {
            if ($it.FullName -and ((Test-SensitivePath $it.FullName) -or (Test-Excluded $it.FullName))) { continue }
            $entries += [PSCustomObject]@{
                kind       = if ($it.PSIsContainer) { 'dir' } else { 'file' }
                path       = $it.FullName
                name       = $it.Name
                size       = if ($it.PSIsContainer) { $null } else { $it.Length }
                modified   = if ($it.LastWriteTime) { $it.LastWriteTime.ToString('o') } else { $null }
                generated  = $now
            }
        }
    } catch { Write-Warning ("跳过: {0} - {1}" -f $root, $_.Exception.Message) }
}

if (-not $NoEnv) {
    foreach ($name in $Env) {
        $val = [Environment]::GetEnvironmentVariable($name)
        if ($OnlyPreview) { Write-Output ("预览环境变量: {0}" -f $name); continue }
        if (-not $val) { continue }
        $entries += [PSCustomObject]@{
            kind       = 'env'
            path       = $null
            name       = $name
            size       = $null
            modified   = $null
            generated  = $now
            value      = $val
        }
    }
}

if ($OnlyPreview) {
    Write-Output '预览完成。确认范围与保存位置后去掉 -OnlyPreview 再执行。'
    exit 0
}

$outDir = Split-Path -Parent $Out
if ($outDir -and -not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

$data = [ordered]@{
    schema       = 1
    adopted_at   = $null
    generated_at = $now
    last_verified = $null
    platform     = 'Windows'
    scan_scope   = $Scope
    exclusions   = $Exclude
    apps         = @()
    inventory    = $entries
}

$data | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Out -Encoding UTF8
Write-Output ("已写入: {0}" -f $Out)
Write-Output ("记录数: {0}" -f $entries.Count)
Write-Output "提示: adopted_at 由用户确认后填写；本表仅列目录与元数据，未读取文件内容。"
