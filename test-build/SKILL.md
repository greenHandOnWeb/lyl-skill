---
name: test-build
description: >-
  Use when the user explicitly invokes `/test-build` to publish the current
  feature branch of a named project, or of the projects already involved in
  the current development work, onto its test branch and deploy that test
  build. dian-ysb-admin, scm-admin, shoppc, chat-socket, xxl-executor, and es
  are in scope.
disable-model-invocation: true
version: 1.5.1
---

# 测试分支合并与部署

## Overview

`/test-build` 对每个目标仓库按顺序做四件事：未提交的先提交、推送当前分支、合并进测试分支并推送、再部署。`dian-ysb-admin`、`shoppc`（药师帮 PC 采购 SPA）与 `scm-admin`（`web/codes/scm-admin`）的测试分支是 `dev`，合并推送后**不部署**。`chat-socket` 的测试分支是 `test`，只在 JumpServer 的 `ceshi42` 上用 `dcmn` 部署。`xxl-executor` 的测试分支是 `test`，只在同一台 `ceshi42` 上执行 `sh /opt/deploy/script/dboot.sh scm`。`es`（`java/lucene/es`）的测试分支是 `test`，**无 Jenkins**；合入后只走 `references/es.md`（整理自飞书《ES 创建索引部署指引》：测服上 192.168.0.42 跑 `deploy_start_v2_auth_test_branch.sh`）。其余项目合并到 `test`，并触发 Jenkins `scm` 视图里对应的测试 Job。

显式调用本 skill 就是执行授权。不要改走 `ysb-jenkins-deploy-gate`，不要再问「要不要部署」。

**Violating the letter of the rules is violating the spirit of the rules.**

## When to Use

- 用户输入 `/test-build`
- 用户点名项目，或当前开发上下文里已经确定涉及哪些仓库

**不要用**：创建合并请求、部署正式/token 环境、回滚。

## 文档分层

| 文件 | 用途 |
|---|---|
| `SKILL.md` | 仓库选择、合并、部署分流 |
| `references/jenkins.md` | Jenkins 登录、匹配 Job、带参数触发；含**已知项目→Job 对应表** |
| `references/chat-socket.md` | `ceshi42` 上执行 `dcmn` |
| `references/xxl-executor.md` | `ceshi42` 上执行 `dboot.sh scm` |
| `references/es.md` | es 测服：飞书《ES 创建索引部署指引》步骤整理（无 Jenkins） |

部署前必须读对应 reference。禁止凭记忆改参数或改菜单选项。用户确认过的项目→Job 对应写入 `references/jenkins.md` 的已知表，下次优先用表，不再因同仓库多 Job 停问。用户确认过的 `dcmn` 菜单选项写入 `references/chat-socket.md`，下次按该文件选，不再为同一项停问。`es` 必须按 `references/es.md`（飞书原文）：测服用 `deploy_start_v2_auth_test_branch.sh`，不要用 master 脚本。

## 核心原则

1. 先确定仓库列表，再对每个仓库独立执行。一个仓库失败不影响下一个，但失败的仓库不得部署。
2. 有未提交改动时先提交，再推送。不改 git config，不 `--force`，不 `--no-verify`。
3. 提交范围是当前分支上未提交的已跟踪改动和未跟踪的项目文件。排除密钥、`.env`、私钥、构建产物、日志和无关的 `.idea/`、`.vscode/`。排除后仍有已跟踪改动，或存在冲突标记时，该仓库停止。
4. `detached HEAD`、当前分支是 `master` / `main` 时，该仓库停止并说明原因。
5. 测试分支：仓库名或 `origin` 地址的 basename 为 `dian-ysb-admin`（含其 worktree）、`shoppc`（含其 worktree，`origin` 多为 `…/shoppc.git`）或 `scm-admin`（含其 worktree，`origin` 多为 `…/web/codes/scm-admin.git`）→ `dev`。其余 → `test`。注意：Jenkins 表里的 `admin`→`scm-admin-test` 指的是 PHP `php/admin.git`，**不是**前端 `scm-admin`。
6. 当前分支已经是目标测试分支时，只推送该分支，不要自己合并自己。
7. 合并冲突处理（在**集成分支**上解，解完再推送；禁止把集成分支 merge 回特性分支）：
   1. 对每个冲突文件，先判定是否为**本次业务文件**（本次特性分支**当次合入改动**所涉业务路径：如本需求/本缺陷相关的 `src/` 业务代码、同域单测、本需求 `TAPD/` / `bug-auto-fix/` 文档等。菜单、路由、公共配置、加密/发票等其他模块，以及特性分支仅因基线带入、**当次 diff 未改**的文件，**一律不算**本次业务文件）。
   2. **与当次修改无关的冲突文件：直接保留集成分支（`dev`/`test`）侧**，不要 abort、不要停问。在合入集成分支的 merge 中执行 `git checkout --ours -- <文件>`（此时 ours = 集成分支），再 `git add`。可在汇报里列出「无关冲突已保留 test/dev」。
   3. **本次业务文件**（即使作者不同人）**必须在集成分支上直接解决**（不要 `merge --abort` 停下来问）。取舍：优先保留**特性分支（theirs）**的完整意图，同时合并集成分支已有的并行改动（两侧各加的 import、字段、分支逻辑都保留）；若冲突落在菜单、路由、公共配置且仍被判定为本次相关，须**合并两侧**（两边条目都保留），不得只留一侧把另一侧删掉。
   4. 同人冲突且文件边界不清时：仍在集成分支上解完，业务意图偏特性分支，非业务/无关文件偏集成分支。
   5. 解决后：`git add` → `git commit`（合并提交）→ `git push` 集成分支 → 切回原特性分支（若合并是在占用集成分支的其他 worktree 完成，则该 worktree **留在**集成分支）。
   6. **`es` 特例**：用户明确要求「合并 test 只用 cherry-pick」时，禁止整分支 `merge`；只 cherry-pick 本次相关 commit 到 `test` 再推送。
8. 合并与推送成功后才部署。`dian-ysb-admin`、`shoppc`、`scm-admin` 到此结束（不触发 Jenkins）。
9. `chat-socket` 只走 `references/chat-socket.md`。禁止为它触发 Jenkins。
10. `xxl-executor` 只走 `references/xxl-executor.md`。禁止为它触发 Jenkins，禁止执行 `dcmn`。
11. `es` 只走 `references/es.md`（飞书指引）。禁止为它触发 Jenkins；测服必须用 `deploy_start_v2_auth_test_branch.sh`，禁止用 master 的 `deploy_start_v2_auth.sh`。
12. 其余项目只走 `references/jenkins.md`。禁止触发 `txy-*`、`*tokentest*`、默认分支不是 `test` 的 Job，禁止 `build_type=rollback`。
13. 在当前 worktree 里切走后，无论部署成败，都切回原来的功能分支。若测试分支被另一个 worktree 占用，过去合并，并把它留在测试分支上。判断该目录是否挡住合并时，忽略未跟踪的非业务文件，不要因此停止，也不要 `git add`、修改或删除它们。非业务文件包括提交说明草稿（`commit-msg-*.txt`、`MERGE_MSG*.txt` 及同类 `*.txt` 草稿）、日志和无关的 `.idea/`、`.vscode/`。已跟踪的业务改动、冲突标记，或会挡住 `switch` / `merge` 的未跟踪业务文件，仍然停止。
14. **禁止把 `dev` / `test`（集成分支）合入特性分支**：本 skill 只做 **特性分支 → 集成分支**。切回 `original_branch` 后结束；不得在特性分支上 `git merge dev` / `git merge test` / `git pull origin dev` 以「与测试分支对齐」。特性线需要基线更新时只可 `merge origin/master`（或用户另行指定的正式基线）。

## 选择仓库

参数里带 `/` 的是分支名，不是项目。只处理用户点名的项目；这个分支只用来选择该项目里要推送的 worktree。别的仓库即使有同名分支，也不要提交、合并或部署。`chat-scoket` 按 `chat-socket` 处理。

按下面顺序确定项目，命中即停：

1. 用户这次点了项目名：只用这些项目。
2. 没点名，但本轮开发已经确认过仓库列表：用那份列表。
3. 否则用当前目录所在的 Git 仓库。

定位目录：

1. 当前 Git 根目录的文件夹名，或 `origin` URL 的 basename（去掉 `.git`）与项目名一致 → 用当前根目录。`dian-ysb-admin`、`scm-admin` 的 worktree 文件夹可以带后缀，只要 origin basename 对应项目名。
2. 否则先用 `E:/work/<项目名>`，没有再看 `E:/work/end/<项目名>`，且必须是 Git 仓库。
3. 仍找不到 → 该项目停止，向用户要路径。不要全盘搜索。

用户给了分支名时，用该项目里已经检出这个分支的 worktree。有多个或一个都没有则停下问，不要改用别的分支，也不要去别的项目找同名分支。没给分支名时，推送当前目录对应的 worktree；当前目录不是该项目时，向用户要路径或分支。

## 每个仓库的步骤

在该仓库根目录执行。开始时记录 `original_branch`。

1. `git status --porcelain=v1 -b`、`git diff` 与 `git rev-parse --abbrev-ref HEAD`。分支不符合核心原则就停止。
2. 没有可提交的改动则跳过本步。否则 `git add` 核心原则第 3 条允许的文件，用简体中文 conventional commit 提交：`feat:` / `fix:` 等加中文描述。本轮或当前仓唯一的 `TAPD/<story_id>/` 能确定真实 `story_id` 时，第一行写成 `[<story_id>] <type>: <中文描述>`。没有真实 ID 时不编造前缀，也不加 `--story=` 占位。钩子失败则停止，不 `--amend`，不 `--no-verify`。
3. 推送当前分支：`git push -u origin HEAD`。已是最新算成功。被拒绝则停止，不合并、不部署。
4. 当前分支已经是测试分支时，跳过第 5–7 步，直接做第 8 步。
5. `git fetch origin`。`origin/<测试分支>` 不存在则停止，不要用功能分支新建 `test` / `dev`。
6. 需要合并时：
   - `git switch <测试分支>`（本地没有则 `git switch -c <测试分支> --track origin/<测试分支>`）
   - `git pull --ff-only origin <测试分支>`
   - `git merge <original_branch> --no-edit`
   - 若出现冲突：按核心原则 7 处理（无关冲突 → `--ours` 保留集成分支；本次业务文件 → 在集成分支解完再继续；禁止因无关冲突 abort）
   - `git push origin <测试分支>`
   - `git switch <original_branch>`（**不得**再 `merge` 集成分支回特性分支，见核心原则 14）
7. `pull` 不能快进、`switch` / `merge` 被已跟踪改动或未跟踪的业务文件挡住：停止并说明，不重置、不删除别人的 worktree。未跟踪的非业务文件（见核心原则 13）不构成阻挡，继续合并。
8. 按核心原则 8–12 部署。

## 合理化借口对照

| 借口 | 现实 |
|---|---|
| “dian-ysb-admin 也触发一下 Jenkins” | 禁止。推送 `dev` 后结束。 |
| “shoppc 合并 dev 后还要跑 Jenkins” | 禁止。`shoppc` 与 `dian-ysb-admin` 一样，推送 `dev` 后结束。 |
| “scm-admin 合 test / 走 scm-admin-test Job” | 禁止。前端 `scm-admin` 合入 `dev` 后结束；`scm-admin-test` 是 PHP `admin`，不是本仓。 |
| “chat-socket 在 scm 视图里找 Job” | 禁止。只走 `ceshi42` 的 `dcmn`。 |
| “xxl-executor 在 scm 里没有 Job，停下问 Job 名” | 禁止。它不走 Jenkins，只在 `ceshi42` 上执行 `dboot.sh scm`。 |
| “xxl-executor 的菜单序号改成 1” | 禁止改**项目**序号；确认序列仍是 `6`(xxl-executor)、`2`(test)、`1`(第一个目标服务器，即使显示 192.168.0.41)、`y`。详见 `references/xxl-executor.md`。 |
| “dboot 和 dcmn 一样，用 dcmn” | 禁止。`xxl-executor` 只用 `dboot.sh scm`。 |
| “es 在 scm 视图找 Job / 没有 Job 就跳过部署” | 禁止。es 无 Jenkins；合入 `test` 后必须走 `references/es.md`（飞书）。 |
| “测服也跑 `deploy_start_v2_auth.sh`” | 禁止。测服用 `deploy_start_v2_auth_test_branch.sh`（飞书原文）。 |
| “飞书指引没打开也能蒙着部署” | 禁止。按 `references/es.md`；登录阻塞等用户。 |
| “加字段直接创建索引” | 禁止。加字段选操作 `1. 更新索引`。 |
| “有未提交改动就停下来等用户” | 先提交再推送。密钥、`.env` 和构建产物除外。 |
| “测试分支目录有 commit-msg / MERGE_MSG 草稿，不干净，停止” | 禁止。这些是未跟踪的非业务文件，忽略并继续合并，不要提交或删除它们。 |
| “别的仓库也有这个分支，一起做” | 禁止。只处理点名的项目。 |
| “测试分支落后了，force push 对齐” | 禁止。 |
| “合完 `dev`/`test` 后把集成分支 merge 回特性分支，保持两边一致” | 禁止。单向 **特性 → 集成分支**；解冲突只在集成分支上完成并推送，切回特性分支后不要 `merge dev`/`test`。要对齐正式线用 `merge origin/master`。 |
| “一有冲突就 abort，即使是和当次改动无关的文件” | 禁止。无关冲突直接 `--ours` 保留集成分支（test/dev），见核心原则 7。 |
| “无关冲突也要停下来问要不要保留 test” | 禁止。与当次修改无关 → 直接保留集成分支，不要问。 |
| “不同人冲突在业务文件上也 abort 停问” | 禁止。业务文件即使作者不同也要在集成分支解完。 |
| “业务文件冲突也整文件 checkout --ours 省事” | 禁止。本次业务文件偏特性分支（theirs），并合并集成分支并行改动；勿用整文件 ours 盖掉本需求改动。 |
| “在特性分支上 pull origin dev 拿最新联调代码” | 禁止。同上，会把并行联调整棵树吃进特性线。 |
| “drug-flow 的 txy Job 也能部署” | 禁止。那是 master/main。 |
| “两个 Job 都像，都点一次” | 禁止。多个匹配就停下问。 |
| “菜单序号应该还是 1 和 2” | 项目和分支按屏幕上的名称选 `chat-socket` 和目标分支。第一台目标服务器已确认是 `2) 192.168.0.42`。随后「以上信息是否正确？(y/n)？」答 `y`（「所有服务器」仍显示 `192.168.0.70` 时也答 `y`）。「是否继续部署到其他服务器？(y/n)？」答 `y`，不要答 `yes`。按 `references/chat-socket.md` 执行，不要再停下来问。 |

## Red Flags — 立刻停下

- 对 `dian-ysb-admin`、`shoppc`、`scm-admin` 打开 Jenkins 构建
- 对 `chat-socket` 触发 Jenkins，或在非 `ceshi42` 上执行 `dcmn`
- 对 `xxl-executor` 触发 Jenkins，执行 `dcmn`，或在非 `ceshi42` 上执行 `dboot.sh`
- 对 `es` 触发 Jenkins，或不按 `references/es.md`（飞书）在测服脚本机执行
- 测服 es 误用 `deploy_start_v2_auth.sh`（master）而非 `deploy_start_v2_auth_test_branch.sh`
- `build_type` 不是 `deploy`，或 Job 名以 `txy-` 开头、含 `tokentest`
- 与当次修改无关的冲突却 `merge --abort` 停问（应 `--ours` 保留集成分支后继续）
- 本次业务文件冲突却整文件 `--ours` 丢掉特性分支改动，或 `merge --abort` 停下不解决
- 无关冲突却用 `--theirs` 用特性分支/master 旧实现覆盖集成分支已有修复
- 有可提交改动却不提交就推送
- 提交密钥、`.env` 或构建产物
- force push、reset、clean
- 当前分支是 `master` / `main` 仍去合并
- 在特性分支上 `merge` / `pull` 集成分支（`dev` / `test`），包括在集成分支上解完冲突后「顺手同步回 feat」

## 输出

每个仓库用这组字段汇报：项目、目录、原分支、提交结果（无改动 / hash / 失败原因）、测试分支、推送结果、合并结果、部署方式（无 / Jenkins Job 与构建号 / dcmn / dboot / es 飞书脚本）、失败原因。`es` 另附：脚本机、所用脚本名、选中的 cluster/index/操作、终端结果摘要。全部仓库结束后停，不要流转 TAPD。
