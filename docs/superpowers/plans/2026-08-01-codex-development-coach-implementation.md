# Codex 开发教练 Skill 实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 交付一个可安装的中文 Codex 开发教练 Skill：它能带领萌新或已有仓库的用户完成真实开发流程，并用模板与安全脚本保存状态、交接和 Git 回溯信息。

**Architecture:** 交付物是一个独立的 Skill 包，根目录的 `SKILL.md` 负责对话、判断和阶段推进；`references/` 保存按需加载的细则；`templates/` 固化项目文档格式；`scripts/` 只做确定性、本地、非覆盖式的文件操作。所有脚本以 PowerShell 编写，不引入第三方运行时，并由原生 PowerShell 测试脚本覆盖关键安全行为。

**Tech Stack:** Markdown、PowerShell 7+（兼容 Windows PowerShell 5.1 语法）、Git CLI（可选）、Codex Skill 目录约定。

## Global Constraints

- 默认交互和生成的项目文档为中文；仅在用户明确要求时改用英文。
- 用户项目目标、需求、命名和 MVP 始终优先；GitHub 仅用于参考，默认不克隆、不复制第三方代码、不把第三方仓库当脚手架。
- GitHub 调研默认在用户描述项目想法后进行，并只给出 2–3 个许可证明确、文档可读、仍在维护且相关的候选。
- 低风险整理、文档草稿、只读诊断和本地验证可以推进；范围、重大技术、外部服务、安全隐私、删除数据、部署权限和连续测试失败必须暂停确认。
- `.codex/project-state.md` 是项目进度的唯一来源；脚本读取或写入它时不得静默覆盖已有内容。
- 脚本必须先预检全部目标，遇到冲突时退出且不写入任何文件；错误输出必须说明恢复方式。
- Git 初始化、提交、连接远程、创建远程仓库、推送、恢复或撤销均需遵循设计文档中的授权和回溯规则；任何可能丢失本地改动的操作必须明确确认。
- 不实现多 Agent 编排、Token 精确计费、第三方仓库自动克隆、独立 Web 平台或 MCP 状态服务。

---

## Planned File Structure

```text
skills/codex-development-coach/
  SKILL.md                         # 主对话流程与阶段化操作规约
  README.md                        # 安装、边界和脚本使用说明
  references/
    workflow.md                    # 新项目/已有仓库的阶段流程与教学话术
    decision-gates.md              # 自动推进与必须确认的边界
    github-research.md             # 参考仓库筛选、输出和合规规则
    git-safety.md                  # Git 检查点、远程操作与安全回溯规则
  templates/
    project-state.md               # 唯一状态来源的初始结构
    prd.md                         # 需求与 MVP 模板
    design.md                      # 技术设计模板
    task-index.md                  # 任务索引模板
    verification.md                # 验证记录模板
    handoff.md                     # 阶段交接模板
    retro.md                       # 项目结束时才生成的复盘模板
  scripts/
    Initialize-CoachProject.ps1    # 安全初始化状态与文档
    Read-CoachState.ps1            # 读取并校验状态为 JSON
    Update-CoachState.ps1          # 追加可追溯状态并更新当前阶段
    New-CoachHandoff.ps1           # 状态和 Git 摘要生成交接文档
  tests/
    CoachScripts.Tests.ps1         # 无第三方依赖的脚本行为测试
```

`skills/codex-development-coach/` 是可分发的完整单元；主 Skill 不包含脚本逻辑实现，只通过相对路径调用脚本。`templates/` 只定义格式，不包含用户项目的虚构内容。`scripts/` 不作产品、技术或风险判断，所有判断均留给 Skill。

## Task 1: 建立 Skill 包骨架与无依赖测试框架

**Files:**
- Create: `skills/codex-development-coach/README.md`
- Create: `skills/codex-development-coach/tests/CoachScripts.Tests.ps1`
- Create directories: `skills/codex-development-coach/references/`, `skills/codex-development-coach/templates/`, `skills/codex-development-coach/scripts/`

**Interfaces:**
- Consumes: 当前仓库只有已确认的设计文档 `docs/superpowers/specs/2026-08-01-codex-development-coach-design.md`。
- Produces: `Invoke-Test`, `Assert-Equal`, `Assert-True` 三个测试辅助函数；后续任务以 `pwsh -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1` 作为统一测试入口。

- [ ] **Step 1: 阅读创建 Skill 的规范，并确定包只包含本地可分发文件**

读取 `skill-creator` 与 `superpowers:writing-skills` 的完整说明；将其中对 frontmatter、目录、引用文件与场景验证的要求记录到实现笔记。不要在用户的全局 Skill 目录安装或覆盖任何现有 Skill。

- [ ] **Step 2: 写入先失败的包结构测试**

在 `CoachScripts.Tests.ps1` 写入以下基础断言与第一组预期路径；在尚未创建文件时，它必须报出缺失路径并以非零退出：

```powershell
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "Assertion failed: $Message" }
}

function Assert-Equal {
    param($Actual, $Expected, [string]$Message)
    if ($Actual -ne $Expected) {
        throw "Assertion failed: $Message. Expected=[$Expected]; Actual=[$Actual]"
    }
}

$packageRoot = Split-Path -Parent $PSScriptRoot
@('SKILL.md', 'README.md', 'scripts/Initialize-CoachProject.ps1',
  'scripts/Read-CoachState.ps1', 'scripts/Update-CoachState.ps1',
  'scripts/New-CoachHandoff.ps1') | ForEach-Object {
    Assert-True (Test-Path (Join-Path $packageRoot $_)) "missing package file $_"
}
```

- [ ] **Step 3: 运行测试，确认它因缺失交付物失败**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 非零退出，错误中含 `missing package file SKILL.md`。

- [ ] **Step 4: 创建目录与 README 的最小实现**

创建列出的目录与 `README.md`。README 必须明确：包可复制到 Codex 本地 Skill 目录后使用；脚本在用户项目目录运行而不应在包目录运行；`Initialize-CoachProject.ps1` 不覆盖文件；远程 Git 操作永远需要用户明确确认。

```markdown
# Codex 开发教练 Skill

这是一个面向编程萌新的真实项目开发教练。安装后，它先理解项目与现状，再以可追溯的文档、验证和 Git 检查点带领用户推进。

## 安全边界

- 初始化、状态更新和交接脚本只处理本地文件；它们绝不创建远程仓库或推送代码。
- 初始化脚本检测到任一目标已存在时会停止，现有文件保持不变。
- Git 的提交、远程关联、推送与回退由 Skill 在取得相应授权后执行。
```

- [ ] **Step 5: 提交骨架变更**

若用户已授权在当前仓库初始化并提交 Git，执行：

```powershell
git add skills/codex-development-coach/README.md skills/codex-development-coach/tests/CoachScripts.Tests.ps1
git commit -m "chore: scaffold development coach skill"
```

当前工作区尚未初始化 Git 时，保留变更并在阶段摘要中说明“等待用户确认初始化 Git”，不自行初始化。

## Task 2: 定义可追溯的中文模板与安全初始化脚本

**Files:**
- Create: `skills/codex-development-coach/templates/project-state.md`
- Create: `skills/codex-development-coach/templates/prd.md`
- Create: `skills/codex-development-coach/templates/design.md`
- Create: `skills/codex-development-coach/templates/task-index.md`
- Create: `skills/codex-development-coach/templates/verification.md`
- Create: `skills/codex-development-coach/templates/handoff.md`
- Create: `skills/codex-development-coach/templates/retro.md`
- Create: `skills/codex-development-coach/scripts/Initialize-CoachProject.ps1`
- Modify: `skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

**Interfaces:**
- Consumes: `Initialize-CoachProject.ps1 -ProjectRoot <string> -TemplateRoot <string> -ProjectName <string> [-ProjectType <string>]`。
- Produces: `.codex/project-state.md`, `docs/prd.md`, `docs/design.md`, `docs/tasks/index.md`, `docs/verification.md`, `docs/handoffs/`；脚本成功时输出一个 JSON 对象，字段为 `action`, `projectRoot`, `created`, `nextStep`。

- [ ] **Step 1: 写入初始化的失败测试**

向测试文件追加隔离临时目录测试。它需要断言首次初始化创建六个文件和三个目录，且第二次运行返回非零并保留原始状态文件：

```powershell
$sandbox = Join-Path ([System.IO.Path]::GetTempPath()) ("coach-test-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $sandbox | Out-Null
$templateRoot = Join-Path $packageRoot 'templates'
$init = Join-Path $packageRoot 'scripts/Initialize-CoachProject.ps1'

& $init -ProjectRoot $sandbox -TemplateRoot $templateRoot -ProjectName '测试项目' | Out-Null
Assert-True (Test-Path (Join-Path $sandbox '.codex/project-state.md')) 'state file created'
Assert-True (Test-Path (Join-Path $sandbox 'docs/tasks/index.md')) 'task index created'
$before = Get-Content -Raw (Join-Path $sandbox '.codex/project-state.md')
$secondExit = 0
try { & $init -ProjectRoot $sandbox -TemplateRoot $templateRoot -ProjectName '测试项目' } catch { $secondExit = 1 }
Assert-Equal $secondExit 1 'second initialization stops safely'
Assert-Equal (Get-Content -Raw (Join-Path $sandbox '.codex/project-state.md')) $before 'existing state preserved'
Remove-Item -LiteralPath $sandbox -Recurse -Force
```

- [ ] **Step 2: 运行测试，确认初始化脚本尚不存在而失败**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 非零退出，首先指出 `scripts/Initialize-CoachProject.ps1` 缺失。

- [ ] **Step 3: 创建模板并实现全量预检的初始化脚本**

模板必须至少具有以下标题，且 `project-state.md` 中的标题拼写是后续读取、更新和交接脚本的固定接口：

```markdown
# 项目状态

## 当前阶段

discovery

## 项目摘要

## 已确认决策

## 当前任务

## 风险与阻塞项

## 验证记录

## Token 记录

实际值或估算值：未记录

## 下一步

等待用户描述项目想法或确认现有仓库诊断。
```

初始化脚本必须先构造以下目标映射，再在写入前一次性检查每一个目标均不存在；任何一个存在时 `throw '初始化已取消：检测到已有项目教练文档。现有文件未被修改；如需继续，请先由用户决定保留、迁移或手动备份。'`：

```powershell
$targets = @{
    '.codex/project-state.md' = 'project-state.md'
    'docs/prd.md'             = 'prd.md'
    'docs/design.md'          = 'design.md'
    'docs/tasks/index.md'     = 'task-index.md'
    'docs/verification.md'    = 'verification.md'
}
```

创建 `.codex`、`docs/tasks`、`docs/handoffs` 后逐个复制对应模板，并将模板中的 `{{项目名称}}`、`{{项目类型}}` 替换为已传入的值；不创建 `docs/RETRO.md`。完成后只输出 JSON：

```powershell
[pscustomobject]@{
    action      = 'initialized'
    projectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
    created     = @('.codex/project-state.md','docs/prd.md','docs/design.md','docs/tasks/index.md','docs/verification.md','docs/handoffs')
    nextStep    = '记录项目摘要，并开始 GitHub 参考调研或已有仓库诊断。'
} | ConvertTo-Json -Depth 3
```

- [ ] **Step 4: 运行所有测试，确认初始化成功且重复运行安全失败**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 结构检查和初始化测试均通过；测试的第二次初始化被捕获，状态文件字节内容不变。

- [ ] **Step 5: 提交模板和初始化能力**

```powershell
git add skills/codex-development-coach/templates skills/codex-development-coach/scripts/Initialize-CoachProject.ps1 skills/codex-development-coach/tests/CoachScripts.Tests.ps1
git commit -m "feat: initialize coach project documents safely"
```

## Task 3: 实现状态读取、校验与无覆盖更新

**Files:**
- Create: `skills/codex-development-coach/scripts/Read-CoachState.ps1`
- Create: `skills/codex-development-coach/scripts/Update-CoachState.ps1`
- Modify: `skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

**Interfaces:**
- Consumes: `Read-CoachState.ps1 -StatePath <string>`；`Update-CoachState.ps1 -StatePath <string> -Phase <string> [-Decision <string[]>] [-Task <string[]>] [-Risk <string[]>] [-Verification <string[]>] [-TokenRecord <string>] [-NextStep <string>]`。
- Produces: 读取脚本输出 JSON，固定字段 `phase`, `summary`, `decisions`, `tasks`, `risks`, `verification`, `tokenRecord`, `nextStep`；更新脚本只追加带 ISO 8601 时间的条目，并把 `当前阶段` 替换为指定的非空阶段值。

- [ ] **Step 1: 写入缺少标题、读取和追加更新的失败测试**

向测试文件追加如下行为检查：

```powershell
$statePath = Join-Path $sandbox '.codex/project-state.md'
$read = Join-Path $packageRoot 'scripts/Read-CoachState.ps1'
$update = Join-Path $packageRoot 'scripts/Update-CoachState.ps1'
$state = (& $read -StatePath $statePath | ConvertFrom-Json)
Assert-Equal $state.phase 'discovery' 'initial phase is readable'
& $update -StatePath $statePath -Phase 'planning' -Decision 'MVP 只包含本地单人使用。' -Task '完成 PRD 草稿。' -NextStep '等待用户确认 MVP。' | Out-Null
$updated = (& $read -StatePath $statePath | ConvertFrom-Json)
Assert-Equal $updated.phase 'planning' 'phase is updated'
Assert-True ($updated.decisions -match 'MVP 只包含本地单人使用。') 'decision is appended'
Copy-Item $statePath "$statePath.bak"
(Get-Content -Raw $statePath).Replace('## 下一步', '## 后续动作') | Set-Content -NoNewline $statePath
$invalidExit = 0
try { & $read -StatePath $statePath } catch { $invalidExit = 1 }
Assert-Equal $invalidExit 1 'missing required heading is rejected'
Move-Item -Force "$statePath.bak" $statePath
```

- [ ] **Step 2: 运行测试，确认读取与更新脚本尚不存在而失败**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 非零退出，结构测试首先报告 `Read-CoachState.ps1` 缺失。

- [ ] **Step 3: 实现严格校验和确定性更新**

两个脚本均使用以下八个必需标题并在缺失任一标题时抛出相同格式错误；任何失败不得写回文件：

```powershell
$requiredHeadings = @(
    '## 当前阶段', '## 项目摘要', '## 已确认决策', '## 当前任务',
    '## 风险与阻塞项', '## 验证记录', '## Token 记录', '## 下一步'
)
```

`Read-CoachState.ps1` 按相邻二级标题切出章节，去除空白后输出 JSON；列表章节返回字符串数组，空章节返回 `@()`。`Update-CoachState.ps1` 必须先读取并校验完整文件到内存、验证 `Phase` 不是空白，再将阶段章节内容替换为该值；传入的数组按以下格式追加到对应章节，而不是改写旧条目：

```text
- [2026-08-01T12:34:56+08:00] 传入的内容
```

`NextStep` 和 `TokenRecord` 有传入值时替换各自章节的正文，未传入时保留原文。成功后输出 `{"action":"updated","phase":"planning","statePath":"..."}` 形式的 JSON，失败时包含“未修改状态文件；请恢复模板标题后重试”。

- [ ] **Step 4: 运行测试，确认读取、更新和损坏状态的保护行为**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: `discovery` 可读取、`planning` 更新成功、决策追加可见；篡改标题后读取失败，随后恢复的文件仍可继续读取。

- [ ] **Step 5: 提交状态管理能力**

```powershell
git add skills/codex-development-coach/scripts/Read-CoachState.ps1 skills/codex-development-coach/scripts/Update-CoachState.ps1 skills/codex-development-coach/tests/CoachScripts.Tests.ps1
git commit -m "feat: add safe coach state management"
```

## Task 4: 实现可恢复的阶段交接摘要

**Files:**
- Create: `skills/codex-development-coach/scripts/New-CoachHandoff.ps1`
- Modify: `skills/codex-development-coach/tests/CoachScripts.Tests.ps1`
- Modify: `skills/codex-development-coach/templates/handoff.md`

**Interfaces:**
- Consumes: `New-CoachHandoff.ps1 -ProjectRoot <string> -StatePath <string> -OutputPath <string> -StageName <string>` 与 Task 3 的 `Read-CoachState.ps1`。
- Produces: 一个此前不存在的 Markdown 交接文件，包含完成内容、决策、当前任务、风险、验证、Token 记录、Git 摘要及可复制的下一步提示词；输出 JSON 字段为 `action`, `outputPath`, `gitRepositoryDetected`, `nextPrompt`。

- [ ] **Step 1: 写入交接文件的失败测试**

追加以下测试；测试项目没有 Git 仓库，因而输出必须明确“不在 Git 仓库中”，而不是报错：

```powershell
$handoff = Join-Path $packageRoot 'scripts/New-CoachHandoff.ps1'
$handoffPath = Join-Path $sandbox 'docs/handoffs/planning.md'
& $handoff -ProjectRoot $sandbox -StatePath $statePath -OutputPath $handoffPath -StageName '规划' | Out-Null
Assert-True (Test-Path $handoffPath) 'handoff file created'
$handoffText = Get-Content -Raw $handoffPath
Assert-True ($handoffText -match '## Git 状态') 'handoff includes git section'
Assert-True ($handoffText -match '未检测到 Git 仓库') 'non-git project is explained'
$existingExit = 0
try { & $handoff -ProjectRoot $sandbox -StatePath $statePath -OutputPath $handoffPath -StageName '规划' } catch { $existingExit = 1 }
Assert-Equal $existingExit 1 'handoff never overwrites an existing file'
```

- [ ] **Step 2: 运行测试，确认交接脚本尚不存在而失败**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 非零退出，结构测试报告 `New-CoachHandoff.ps1` 缺失。

- [ ] **Step 3: 实现交接脚本，处理 Git 存在与不存在两种情况**

脚本必须先校验状态、项目根目录与输出路径父目录，并拒绝覆盖已有输出文件。通过 `git -C $ProjectRoot rev-parse --is-inside-work-tree` 检测 Git；检测失败时写入固定文本 `未检测到 Git 仓库：尚无本地提交、未提交变更或推送状态。`。检测成功时只读执行以下命令，并将其结果列在交接中：

```powershell
git -C $ProjectRoot status --short
git -C $ProjectRoot log -1 --oneline
git -C $ProjectRoot remote -v
```

生成文档必须具有下列标题与具体状态章节：

```markdown
# {{阶段名称}}阶段交接

## 已完成内容
## 已确认决策
## 当前任务
## 验证结果
## 风险与未解决问题
## Token 记录
## Git 状态
## 下一步提示词
```

下一步提示词固定以 `请先读取 .codex/project-state.md 和本交接文档，再继续 {{阶段名称}} 后的工作。` 开头。成功后输出 JSON；输出文件冲突时抛出“交接未生成，现有文件未被修改”。

- [ ] **Step 4: 运行全量测试，确认无 Git 与重复生成均安全**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 所有断言通过；第一次创建交接，第二次请求被拒绝且原交接内容未变。

- [ ] **Step 5: 提交交接能力**

```powershell
git add skills/codex-development-coach/scripts/New-CoachHandoff.ps1 skills/codex-development-coach/templates/handoff.md skills/codex-development-coach/tests/CoachScripts.Tests.ps1
git commit -m "feat: generate safe project handoffs"
```

## Task 5: 编写主 Skill 和按需参考规则

**Files:**
- Create: `skills/codex-development-coach/SKILL.md`
- Create: `skills/codex-development-coach/references/workflow.md`
- Create: `skills/codex-development-coach/references/decision-gates.md`
- Create: `skills/codex-development-coach/references/github-research.md`
- Create: `skills/codex-development-coach/references/git-safety.md`
- Modify: `skills/codex-development-coach/README.md`
- Modify: `skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

**Interfaces:**
- Consumes: 四个 PowerShell 脚本、七个模板和用户的一句话想法或已有项目目录。
- Produces: 统一的聊天教练行为：项目入口诊断、GitHub 借鉴调研、需求与 MVP、阶段教学、文件化状态、Git 检查点、验证、交接和按需复盘。

- [ ] **Step 1: 写入 Skill 内容完整性失败测试**

在测试中加载 `SKILL.md`，断言它包含 frontmatter、`references/workflow.md`、`.codex/project-state.md`、`GitHub`、`不克隆`、`确认`、`git diff` 与 `git revert`；并断言四个 reference 文件都存在：

```powershell
$skillText = Get-Content -Raw (Join-Path $packageRoot 'SKILL.md')
@('---', 'references/workflow.md', '.codex/project-state.md', 'GitHub', '不克隆', '确认', 'git diff', 'git revert') |
    ForEach-Object { Assert-True ($skillText -match [regex]::Escape($_)) "SKILL.md contains $_" }
@('workflow.md','decision-gates.md','github-research.md','git-safety.md') |
    ForEach-Object { Assert-True (Test-Path (Join-Path $packageRoot "references/$_")) "reference exists $_" }
```

- [ ] **Step 2: 运行测试，确认主 Skill 与参考文件尚不存在而失败**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 非零退出，结构测试报告 `SKILL.md` 缺失。

- [ ] **Step 3: 编写主 Skill 的入口、状态恢复和阶段输出格式**

`SKILL.md` 必须有精确的 frontmatter：

```markdown
---
name: codex-development-coach
description: 用中文带领编程萌新或已有项目用户完成真实的软件开发流程；在需求、MVP、GitHub 借鉴、实现、验证、Git 检查点、交接与复盘中解释原因并维护可恢复状态。用户提出项目想法、想继续开发、诊断已有仓库、整理开发流程或需要 Git 回溯时使用。
---
```

主流程按以下固定顺序定义：先读取 `.codex/project-state.md`（存在时）并报告恢复结论；没有状态时辨别“新想法”或“已有仓库”；已有仓库先只读检查目录、依赖、Git、文档、测试和风险；新想法从一句话开始逐步追问。只在用户确认后调用初始化脚本；状态缺失不自行重建，而是解释影响并请求确认。每一阶段的回复都必须按“阶段与意义 / 目标与决策 / 建议和自动动作 / 产出 / 验证与要学会什么 / 完成摘要和下一步提示词”展示。

- [ ] **Step 4: 编写四份参考规则，覆盖每一个已确认产品决策**

`workflow.md` 要将流程固定为“入口诊断 → GitHub 调研 → 需求澄清与 MVP → 设计 → 任务拆分 → 实现 → 验证 → 交接 → 按需复盘”，并在每阶段写出给萌新的朴素解释、更新哪些文档和何时生成交接。`decision-gates.md` 使用两张明确清单：可自动推进的“只读诊断、文档草稿、状态读取、确定性本地脚本和低风险本地验证”，以及必须确认的七类情形。`github-research.md` 要规定 2–3 项候选的输出字段为“链接、许可证、维护信号、可借鉴点、如何改造成用户项目、风险”，并固定说明不克隆、不复制代码、不得暴露密钥或用户数据。`git-safety.md` 要规定先 `git status`，Git 不存在时先解释、再确认初始化；只有首次授权后才能执行范围明确的 `git add` 和 `git commit`；远程、推送和创建仓库逐次确认；查看用 `git log`/`git diff`，指定文件恢复和本地改动冲突先展示影响，已推送提交优先 `git revert`，不使用强制推送或静默覆盖。

- [ ] **Step 5: 补充 README 的实际安装和调用示例**

README 增加两个最小示例：

```powershell
# 在用户明确确认后，为一个新项目创建文档骨架
pwsh -NoProfile -File .\scripts\Initialize-CoachProject.ps1 `
  -ProjectRoot C:\path\to\project `
  -TemplateRoot .\templates `
  -ProjectName '我的项目'

# 读取跨会话恢复所需的状态
pwsh -NoProfile -File .\scripts\Read-CoachState.ps1 `
  -StatePath C:\path\to\project\.codex\project-state.md
```

安装说明只写复制 Skill 包到用户选择的 Codex Skill 目录并重新打开会话；不自动执行安装，不将全局目录写死在命令里。

- [ ] **Step 6: 运行测试，确认全部交付物和关键安全措辞存在**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 所有结构、脚本和内容断言通过。

- [ ] **Step 7: 提交主 Skill 与参考规则**

```powershell
git add skills/codex-development-coach/SKILL.md skills/codex-development-coach/references skills/codex-development-coach/README.md skills/codex-development-coach/tests/CoachScripts.Tests.ps1
git commit -m "feat: add guided development coach workflow"
```

## Task 6: 场景验证、Skill 质量检查与交付说明

**Files:**
- Modify: `skills/codex-development-coach/tests/CoachScripts.Tests.ps1`
- Modify: `skills/codex-development-coach/README.md`
- Modify if needed: `skills/codex-development-coach/SKILL.md`, `skills/codex-development-coach/references/*.md`, `skills/codex-development-coach/templates/*.md`, `skills/codex-development-coach/scripts/*.ps1`

**Interfaces:**
- Consumes: 完整 Skill 包、Task 1–5 的测试入口及 `superpowers:writing-skills` 的验证要求。
- Produces: 验证记录，证明 MVP 场景、文件安全性与教学/合规边界均已覆盖；README 给出明确的已验证能力与非目标。

- [ ] **Step 1: 为 Git 仓库分支添加交接测试**

在测试临时目录中初始化只含本地提交的 Git 仓库（仅在 Git CLI 可用时运行），创建交接文档后断言其中含最后一次提交和未提交变更段落；Git 不可用时输出 `SKIP: git CLI unavailable`，而不是让整套测试失败：

```powershell
if (Get-Command git -ErrorAction SilentlyContinue) {
    git -C $sandbox init | Out-Null
    git -C $sandbox config user.email 'coach-test@example.invalid'
    git -C $sandbox config user.name 'Coach Test'
    git -C $sandbox add .codex/project-state.md
    git -C $sandbox commit -m 'test: state checkpoint' | Out-Null
    # 使用一个此前不存在的 OutputPath 调用 New-CoachHandoff.ps1，并断言正文含 test: state checkpoint。
} else {
    Write-Host 'SKIP: git CLI unavailable'
}
```

- [ ] **Step 2: 运行测试，确认 Git 情形在实现前失败或缺少断言**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 若 Git 可用，新增断言失败，直到交接脚本包含最后提交信息；若 Git 不可用，仅打印 SKIP 并继续其他测试。

- [ ] **Step 3: 修正交接脚本或测试隔离，使 Git 与非 Git 两个场景都可重复运行**

确保 Git 场景使用独立的临时输出文件而不触发“禁止覆盖”保护；继续保留无 Git 的固定说明。不得为通过测试而关闭输出存在检查、跳过状态校验或写入远程仓库。

- [ ] **Step 4: 用写 Skill 的质量流程进行场景审查**

依照 `superpowers:writing-skills` 执行并记录以下四个口头场景：

1. 用户说“我想做一个记账小程序”时，Skill 从一句话开始、默认 GitHub 调研、给 2–3 个借鉴映射并确认 MVP，不克隆代码。
2. 用户打开已有仓库时，Skill 先只读诊断并用普通话解释结论，未确认前不修改业务代码。
3. 用户要求提交或推送时，Skill 先显示变更和范围；推送前显示远程目标、权限和上传内容并要求确认。
4. 用户做错后要求回溯时，Skill 先查看 `git log` 与 `git diff`；有未提交改动时不覆盖；已推送提交用 `git revert` 建议而非改写历史。

对于每个场景，确认回答包含阶段意义、当前产物、验证方法、用户学会的能力和下一步提示词。发现歧义时直接修订对应文件，并再次执行所有测试。

- [ ] **Step 5: 运行最终全量验证并扫描禁止占位语**

Run: `pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1`

Expected: 退出码为 0。

Run: `rg -n "TBD|TODO|implement later|fill in details|待定|占位" skills/codex-development-coach`

Expected: 无匹配结果。

- [ ] **Step 6: 在 README 记录验证方式、MVP 边界与安装后首句示例**

追加以下内容：

```markdown
## 验证

在包根目录的上一级执行：

```powershell
pwsh -NoProfile -File skills/codex-development-coach/tests/CoachScripts.Tests.ps1
```

## 安装后的第一句话

“我有一个项目想法：……”，或“请先只读诊断这个已有仓库：……”。

## 首版非目标

不包含多 Agent 编排、精确 Token 计费、第三方代码自动克隆、独立 Web 平台和 MCP 状态服务。
```

- [ ] **Step 7: 提交验证与交付文档**

```powershell
git add skills/codex-development-coach
git commit -m "test: verify development coach skill scenarios"
```

## Spec Coverage Review

- 聊天教练、新项目与已有仓库入口：Task 5 的主流程与 `workflow.md`。
- GitHub 默认调研、借鉴而非复制、许可证/密钥/数据边界：Task 5 的 `github-research.md`。
- MVP、阶段教学、关键决策门禁、无练习：Task 5 的主流程、`workflow.md` 和 `decision-gates.md`。
- 状态、PRD、设计、任务、验证、交接、复盘模板：Task 2；状态/交接读写：Task 3–4。
- 跨会话恢复和阶段交接：Task 3–5。
- Git 提交、远程确认和安全回溯：Task 5 的 `git-safety.md`，Task 4/6 记录 Git 摘要与验证。
- “主 Skill + 模板 + 少量脚本”、脚本不作判断、错误不覆盖：Task 1–4。
- MVP 非目标：Task 5 README 与 Task 6 验收。

## Plan Self-Review

- 已逐项映射设计文档第 1–8 节；没有未覆盖的 MVP 要求。
- 占位词扫描的匹配仅出现在 Task 6 的交付物扫描命令及本项审计说明中；没有任何任务把它们作为待办或模糊实现指令。
- 脚本接口在 Task 2–4 定义后才被 Task 5–6 消费；状态字段、文件名和固定标题全程一致。
