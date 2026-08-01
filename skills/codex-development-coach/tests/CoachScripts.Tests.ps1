Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        throw "Assertion failed: $Message"
    }
}

function Assert-Equal {
    param($Actual, $Expected, [string]$Message)
    if ($Actual -ne $Expected) {
        throw "Assertion failed: $Message. Expected=[$Expected]; Actual=[$Actual]"
    }
}

$packageRoot = Split-Path -Parent $PSScriptRoot
$skillPath = Join-Path $packageRoot 'SKILL.md'
Assert-True (Test-Path -LiteralPath $skillPath) 'missing package file SKILL.md'

Write-Host 'PASS: package structure'

$initializePath = Join-Path $packageRoot 'scripts/Initialize-CoachProject.ps1'
Assert-True (Test-Path -LiteralPath $initializePath) 'missing initialization script'

$sandbox = Join-Path ([System.IO.Path]::GetTempPath()) ("coach-test-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $sandbox | Out-Null
try {
    $result = & $initializePath -ProjectRoot $sandbox -TemplateRoot (Join-Path $packageRoot 'assets/templates') -ProjectName '测试项目' | ConvertFrom-Json
    Assert-Equal $result.action 'initialized' 'initialization reports success'
    $statePath = Join-Path $sandbox '.codex/project-state.md'
    Assert-True (Test-Path -LiteralPath $statePath) 'state file created'
    $before = Get-Content -Raw -LiteralPath $statePath
    $secondFailed = $false
    try { & $initializePath -ProjectRoot $sandbox -TemplateRoot (Join-Path $packageRoot 'assets/templates') -ProjectName '测试项目' | Out-Null } catch { $secondFailed = $true }
    Assert-True $secondFailed 'second initialization stops safely'
    Assert-Equal (Get-Content -Raw -LiteralPath $statePath) $before 'existing state preserved'
} finally {
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host 'PASS: safe initialization'

$readStatePath = Join-Path $packageRoot 'scripts/Read-CoachState.ps1'
$updateStatePath = Join-Path $packageRoot 'scripts/Update-CoachState.ps1'
Assert-True (Test-Path -LiteralPath $readStatePath) 'missing state reader'
Assert-True (Test-Path -LiteralPath $updateStatePath) 'missing state updater'

$stateSandbox = Join-Path ([System.IO.Path]::GetTempPath()) ("coach-state-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $stateSandbox | Out-Null
try {
    & $initializePath -ProjectRoot $stateSandbox -TemplateRoot (Join-Path $packageRoot 'assets/templates') -ProjectName '状态测试' | Out-Null
    $statePath = Join-Path $stateSandbox '.codex/project-state.md'
    Assert-Equal ((& $readStatePath -StatePath $statePath | ConvertFrom-Json).phase) 'discovery' 'initial phase is readable'
    & $updateStatePath -StatePath $statePath -Phase 'planning' -Decision 'MVP 是本地单人使用。' -NextStep '等待确认。' | Out-Null
    $state = & $readStatePath -StatePath $statePath | ConvertFrom-Json
    Assert-Equal $state.phase 'planning' 'phase is updated'
    Assert-True ($state.decisions -match 'MVP 是本地单人使用。') 'decision is appended'
} finally {
    Remove-Item -LiteralPath $stateSandbox -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host 'PASS: safe state management'

$handoffPath = Join-Path $packageRoot 'scripts/New-CoachHandoff.ps1'
Assert-True (Test-Path -LiteralPath $handoffPath) 'missing handoff generator'

$handoffSandbox = Join-Path ([System.IO.Path]::GetTempPath()) ("coach-handoff-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $handoffSandbox | Out-Null
try {
    & $initializePath -ProjectRoot $handoffSandbox -TemplateRoot (Join-Path $packageRoot 'assets/templates') -ProjectName '交接测试' | Out-Null
    $outputPath = Join-Path $handoffSandbox 'docs/handoffs/discovery.md'
    & $handoffPath -ProjectRoot $handoffSandbox -StatePath (Join-Path $handoffSandbox '.codex/project-state.md') -OutputPath $outputPath -StageName '发现' | Out-Null
    Assert-True ((Get-Content -Raw -LiteralPath $outputPath) -match '未检测到 Git 仓库') 'handoff explains a non-git project'
} finally {
    Remove-Item -LiteralPath $handoffSandbox -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host 'PASS: handoff generation'

@('references/workflow.md','references/decision-gates.md','references/github-research.md','references/git-safety.md') | ForEach-Object {
    Assert-True (Test-Path -LiteralPath (Join-Path $packageRoot $_)) "missing reference $_"
}
$skillText = Get-Content -Raw -LiteralPath $skillPath
@('assets/templates','GitHub','不克隆','git diff','git revert','.codex/project-state.md') | ForEach-Object {
    Assert-True ($skillText -match [regex]::Escape($_)) "skill is missing $_"
}
@('即使用户要求克隆','已有仓库必须先只读诊断','推送必须先显示目标、权限和上传范围','不得执行 `git reset --hard`') | ForEach-Object {
    Assert-True ($skillText -match [regex]::Escape($_)) "skill closes loophole: $_"
}

Write-Host 'PASS: coach workflow content'
