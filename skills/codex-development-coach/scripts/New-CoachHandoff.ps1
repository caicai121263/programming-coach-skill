[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$ProjectRoot,
    [Parameter(Mandatory)] [string]$StatePath,
    [Parameter(Mandatory)] [string]$OutputPath,
    [Parameter(Mandatory)] [string]$StageName
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) { throw '交接未生成：项目目录不存在，未修改任何文件。' }
if (Test-Path -LiteralPath $OutputPath) { throw '交接未生成，现有文件未被修改。请使用新的交接文件名。' }
$parent = Split-Path -Parent $OutputPath
if (-not (Test-Path -LiteralPath $parent -PathType Container)) { throw '交接未生成：输出目录不存在，未修改任何文件。' }
$reader = Join-Path $PSScriptRoot 'Read-CoachState.ps1'
$state = & $reader -StatePath $StatePath | ConvertFrom-Json

$isGit = $false
if (Get-Command git -ErrorAction SilentlyContinue) {
    $savedErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $gitProbe = git -C $ProjectRoot rev-parse --is-inside-work-tree 2>$null
    $ErrorActionPreference = $savedErrorActionPreference
    $isGit = ($LASTEXITCODE -eq 0 -and $gitProbe -eq 'true')
}
if ($isGit) {
    $gitStatus = (git -C $ProjectRoot status --short 2>$null | Out-String).Trim()
    if ([string]::IsNullOrWhiteSpace($gitStatus)) { $gitStatus = '工作区干净。' }
    $gitLog = (git -C $ProjectRoot log -1 --oneline 2>$null | Out-String).Trim()
    $gitRemote = (git -C $ProjectRoot remote -v 2>$null | Out-String).Trim()
    $gitText = "最近提交：$gitLog`r`n未提交变更：$gitStatus`r`n远程：$gitRemote"
} else {
    $gitText = '未检测到 Git 仓库：尚无本地提交、未提交变更或推送状态。'
}

function Render-Items($Items) { if ($null -eq $Items -or @($Items).Count -eq 0) { return '无。' }; return (@($Items) -join "`r`n") }
$document = @"
# $StageName 阶段交接

## 已完成内容

$(Render-Items $state.verification)

## 已确认决策

$(Render-Items $state.decisions)

## 当前任务

$(Render-Items $state.tasks)

## 验证结果

$(Render-Items $state.verification)

## 风险与未解决问题

$(Render-Items $state.risks)

## Token 记录

$($state.tokenRecord)

## Git 状态

$gitText

## 下一步提示词

请先读取 .codex/project-state.md 和本交接文档，再继续 $StageName 后的工作。当前下一步：$($state.nextStep)
"@
Set-Content -LiteralPath $OutputPath -Value $document -NoNewline -Encoding UTF8
[pscustomobject]@{ action = 'handoff-created'; outputPath = (Resolve-Path -LiteralPath $OutputPath).Path; gitRepositoryDetected = $isGit; nextPrompt = "请先读取 .codex/project-state.md 和本交接文档，再继续 $StageName 后的工作。" } | ConvertTo-Json
