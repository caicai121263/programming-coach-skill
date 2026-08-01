[CmdletBinding()]
param([Parameter(Mandatory)] [string]$StatePath)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$requiredHeadings = @('## 当前阶段','## 项目摘要','## 已确认决策','## 当前任务','## 风险与阻塞项','## 验证记录','## Token 记录','## 下一步')

if (-not (Test-Path -LiteralPath $StatePath -PathType Leaf)) { throw '无法读取状态文件；未修改任何文件。请确认 .codex/project-state.md 存在。' }
$content = Get-Content -Raw -LiteralPath $StatePath
foreach ($heading in $requiredHeadings) {
    if ($content -notmatch [regex]::Escape($heading)) { throw "状态文件缺少标题 $heading；未修改状态文件；请恢复模板标题后重试。" }
}

function Get-Section([string]$Heading) {
    $pattern = '(?ms)^' + [regex]::Escape($Heading) + '\r?\n(.*?)(?=^## |\z)'
    return ([regex]::Match($content, $pattern)).Groups[1].Value.Trim()
}
function Get-Items([string]$Heading) {
    $text = Get-Section $Heading
    if ([string]::IsNullOrWhiteSpace($text)) { return @() }
    return @($text -split "`r?`n" | Where-Object { $_.Trim() -ne '' })
}

[pscustomobject]@{
    phase = Get-Section '## 当前阶段'
    summary = Get-Section '## 项目摘要'
    decisions = Get-Items '## 已确认决策'
    tasks = Get-Items '## 当前任务'
    risks = Get-Items '## 风险与阻塞项'
    verification = Get-Items '## 验证记录'
    tokenRecord = Get-Section '## Token 记录'
    nextStep = Get-Section '## 下一步'
} | ConvertTo-Json -Depth 4
