[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$ProjectRoot,
    [Parameter(Mandatory)] [string]$TemplateRoot,
    [Parameter(Mandatory)] [string]$ProjectName,
    [string]$ProjectType = '未指定'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) { throw '初始化已取消：项目目录不存在；现有文件未被修改。请确认目录后重试。' }
if (-not (Test-Path -LiteralPath $TemplateRoot -PathType Container)) { throw '初始化已取消：模板目录不存在；现有文件未被修改。请检查 Skill 安装完整性。' }

$targets = [ordered]@{
    '.codex/project-state.md' = 'project-state.md'
    'docs/prd.md' = 'prd.md'
    'docs/design.md' = 'design.md'
    'docs/tasks/index.md' = 'task-index.md'
    'docs/verification.md' = 'verification.md'
}

foreach ($relativePath in $targets.Keys) {
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot $relativePath)) {
        throw '初始化已取消：检测到已有项目教练文档。现有文件未被修改；如需继续，请先由用户决定保留、迁移或手动备份。'
    }
}
foreach ($templateName in $targets.Values) {
    if (-not (Test-Path -LiteralPath (Join-Path $TemplateRoot $templateName) -PathType Leaf)) {
        throw "初始化已取消：缺少模板 $templateName；现有文件未被修改。请恢复 Skill 资源后重试。"
    }
}

@('.codex', 'docs', 'docs/tasks', 'docs/handoffs') | ForEach-Object {
    $directory = Join-Path $ProjectRoot $_
    if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory | Out-Null }
}

foreach ($relativePath in $targets.Keys) {
    $content = Get-Content -Raw -LiteralPath (Join-Path $TemplateRoot $targets[$relativePath])
    $content = $content.Replace('{{项目名称}}', $ProjectName).Replace('{{项目类型}}', $ProjectType)
    Set-Content -LiteralPath (Join-Path $ProjectRoot $relativePath) -Value $content -NoNewline -Encoding UTF8
}

[pscustomobject]@{
    action = 'initialized'
    projectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
    created = @('.codex/project-state.md','docs/prd.md','docs/design.md','docs/tasks/index.md','docs/verification.md','docs/handoffs')
    nextStep = '记录项目摘要，并开始 GitHub 参考调研或已有仓库诊断。'
} | ConvertTo-Json -Depth 3
