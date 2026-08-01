[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$StatePath,
    [Parameter(Mandatory)] [string]$Phase,
    [string[]]$Decision,
    [string[]]$Task,
    [string[]]$Risk,
    [string[]]$Verification,
    [string]$TokenRecord,
    [string]$NextStep
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($Phase)) { throw '状态更新已取消：阶段不能为空；未修改状态文件。' }
if (-not (Test-Path -LiteralPath $StatePath -PathType Leaf)) { throw '状态更新已取消：找不到状态文件；未修改任何文件。' }
$content = Get-Content -Raw -LiteralPath $StatePath
$requiredHeadings = @('## 当前阶段','## 项目摘要','## 已确认决策','## 当前任务','## 风险与阻塞项','## 验证记录','## Token 记录','## 下一步')
foreach ($heading in $requiredHeadings) { if ($content -notmatch [regex]::Escape($heading)) { throw "状态文件缺少标题 $heading；未修改状态文件；请恢复模板标题后重试。" } }

function Set-Section([string]$Text, [string]$Heading, [string]$Value) {
    $pattern = '(?ms)(^' + [regex]::Escape($Heading) + '\r?\n)(.*?)(?=^## |\z)'
    return [regex]::Replace($Text, $pattern, ('$1' + $Value.Trim() + "`r`n"), 1)
}
function Add-Items([string]$Text, [string]$Heading, [string[]]$Items) {
    if ($null -eq $Items -or $Items.Count -eq 0) { return $Text }
    $existing = ([regex]::Match($Text, '(?ms)^' + [regex]::Escape($Heading) + '\r?\n(.*?)(?=^## |\z)')).Groups[1].Value.TrimEnd()
    $stamp = [DateTimeOffset]::Now.ToString('o')
    $additions = @($Items | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object { '- [' + $stamp + '] ' + $_.Trim() }) -join "`r`n"
    if ([string]::IsNullOrWhiteSpace($additions)) { return $Text }
    $value = if ([string]::IsNullOrWhiteSpace($existing)) { $additions } else { $existing + "`r`n" + $additions }
    return Set-Section $Text $Heading $value
}

$updated = Set-Section $content '## 当前阶段' $Phase
$updated = Add-Items $updated '## 已确认决策' $Decision
$updated = Add-Items $updated '## 当前任务' $Task
$updated = Add-Items $updated '## 风险与阻塞项' $Risk
$updated = Add-Items $updated '## 验证记录' $Verification
if ($PSBoundParameters.ContainsKey('TokenRecord')) { $updated = Set-Section $updated '## Token 记录' $TokenRecord }
if ($PSBoundParameters.ContainsKey('NextStep')) { $updated = Set-Section $updated '## 下一步' $NextStep }
Set-Content -LiteralPath $StatePath -Value $updated -NoNewline -Encoding UTF8
[pscustomobject]@{ action = 'updated'; phase = $Phase; statePath = (Resolve-Path -LiteralPath $StatePath).Path } | ConvertTo-Json
