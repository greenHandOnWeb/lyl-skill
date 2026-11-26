---
name: test-build
description: >-
  Use when the user explicitly invokes `/test-build` to publish the current
  feature branch of a named project, or of the projects already involved in
  the current development work, onto its test branch and deploy that test
  build. dian-ysb-admin, scm-admin, shoppc, chat-socket, and xxl-executor are in scope.
disable-model-invocation: true
version: 1.3.9
---

# 测试分支合并与部署

## Overview

`/test-build` 对每个目标仓库按顺序做四件事：未提交的先提交、推送当前分支、合并进测试分支并推送、再部署。`dian-ysb-admin`、`shoppc`（药师帮 PC 采购 SPA）与 `scm-admin`（`web/codes/scm-admin`）的测试分支是 `dev`，合并推送后**不部署**。`chat-socket` 的测试分支是 `test`，只在 JumpServer 的 `ceshi42` 上用 `dcmn` 部署。`xxl-executor` 的测试分支是 `test`，只在同一台 `ceshi42` 上执行 `sh /opt/deploy/script/dboot.sh scm`。其余项目合并到 `test`，并触发 Jenkins `scm` 视图里对应的测试 Job。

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

部署前必须读对应 reference。禁止凭记忆改参数或改菜单选项。用户确认过的项目→Job 对应写入 `references/jenkins.md` 的已知表，下次优先用表，不再因同仓库多 Job 停问。用户确认过的 `dcmn` 菜单选项写入 `references/chat-socket.md`，下次按该文件选，不再为同一项停问。

## 核心原则

1. 先确定仓库列表，再对每个仓库独立执行。一个仓库失败不影响下一个，但失败的仓库不得部署。
2. 有未提交改动时先提交，再推送。不改 git config，不 `--force`，不 `--no-verify`。
3. 提交范围是当前分支上未提交的已跟踪改动和未跟踪的项目文件。排除密钥、`.env`、私钥、构建产物、日志和无关的 `.idea/`、`.vscode/`。排除后仍有已跟踪改动，或存在冲突标记时，该仓库停止。
4. `detached HEAD`、当前分支是 `master` / `main` 时，该仓库停止并说明原因。
5. 测试分支：仓库名或 `origin` 地址的 basename 为 `dian-ysb-admin`（含其 worktree）、`shoppc`（含其 worktree，`origin` 多为 `…/shoppc.git`）或 `scm-admin`（含其 worktree，`origin` 多为 `…/web/codes/scm-admin.git`）→ `dev`。其余 → `test`。注意：Jenkins 表里的 `admin`→`scm-admin-test` 指的是 PHP `php/admin.git`，**不是**前端 `scm-admin`。
6. 当前分支已经是目标测试分支时，只推送该分支，不要自己合并自己。
7. 合并冲突处理（在**集成分支**上解，解完再推送；禁止把集成分支 merge 回特性分支）：
   1. 对每个冲突文件，先判定是否为**本次业务文件**（本次特性分支改动所涉业务路径：如本需求/本缺陷相关的 `src/` 业务代码、同域单测、本需求 `TAPD/` / `bug-auto-fix/` 文档等；菜单、路由、公共配置、与本需求无关的其他模块**不算**本次业务文件）。再用 `git log` / `git blame` 对照「集成分支侧引入该段的提交」与「本次合入的特性分支相关提交」的 `author`（优先 email，其次 name）。
   2. **必须在集成分支上直接解决**（不要 `merge --abort` 停下来问）当满足任一：
      - **同一人**（与当前特性分支本次合入改动的作者一致，或冲突两侧 author 为同一人）；或
      - 冲突文件是**本次业务文件**（即使作者不同人也要解）。
      取舍原则：本次业务文件优先保留**特性分支（theirs，在合入集成分支时）**的完整意图，同时合并集成分支已有的并行改动（如两侧各加的 import、字段、分支逻辑都保留）；菜单、路由、公共配置等并行改动须**合并两侧**（两边条目都保留），不得只留一侧把另一侧菜单项删掉。解决后 `git add` → `git commit`（合并提交）→ `git push` 集成分支 → 切回原特性分支。
   3. **仅当**冲突文件**不是**本次业务文件、**且**作者不同人（或无法确认作者）时：才 `git merge --abort`，切回原分支，不推送测试分支，不部署，并在汇报里列出冲突文件与双方作者。
8. 合并与推送成功后才部署。`dian-ysb-admin`、`shoppc`、`scm-admin` 到此结束（不触发 Jenkins）。
9. `chat-socket` 只走 `references/chat-socket.md`。禁止为它触发 Jenkins。
10. `xxl-executor` 只走 `references/xxl-executor.md`。禁止为它触发 Jenkins，禁止执行 `dcmn`。
11. 其余项目只走 `references/jenkins.md`。禁止触发 `txy-*`、`*tokentest*`、默认分支不是 `test` 的 Job，禁止 `build_type=rollback`。
12. 在当前 worktree 里切走后，无论部署成败，都切回原来的功能分支。若测试分支被另一个 worktree 占用，过去合并，并把它留在测试分支上。判断该目录是否挡住合并时，忽略未跟踪的非业务文件，不要因此停止，也不要 `git add`、修改或删除它们。非业务文件包括提交说明草稿（`commit-msg-*.txt`、`MERGE_MSG*.txt` 及同类 `*.txt` 草稿）、日志和无关的 `.idea/`、`.vscode/`。已跟踪的业务改动、冲突标记，或会挡住 `switch` / `merge` 的未跟踪业务文件，仍然停止。
13. **禁止把 `dev` / `test`（集成分支）合入特性分支**：本 skill 只做 **特性分支 → 集成分支**。切回 `original_branch` 后结束；不得在特性分支上 `git merge dev` / `git merge test` / `git pull origin dev` 以「与测试分支对齐」。特性线需要基线更新时只可 `merge origin/master`（或用户另行指定的正式基线）。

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
   - 若出现冲突：按核心原则 7 处理（本次业务文件或同人 → 在集成分支解完再继续；非业务文件且不同人 → abort 并停止本仓）
   - `git push origin <测试分支>`
   - `git switch <original_branch>`（**不得**再 `merge` 集成分支回特性分支，见核心原则 13）
7. `pull` 不能快进、`switch` / `merge` 被已跟踪改动或未跟踪的业务文件挡住：停止并说明，不重置、不删除别人的 worktree。未跟踪的非业务文件（见核心原则 12）不构成阻挡，继续合并。
8. 按核心原则 8–11 部署。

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
| “有未提交改动就停下来等用户” | 先提交再推送。密钥、`.env` 和构建产物除外。 |
| “测试分支目录有 commit-msg / MERGE_MSG 草稿，不干净，停止” | 禁止。这些是未跟踪的非业务文件，忽略并继续合并，不要提交或删除它们。 |
| “别的仓库也有这个分支，一起做” | 禁止。只处理点名的项目。 |
| “测试分支落后了，force push 对齐” | 禁止。 |
| “合完 `dev`/`test` 后把集成分支 merge 回特性分支，保持两边一致” | 禁止。单向 **特性 → 集成分支**；解冲突只在集成分支上完成并推送，切回特性分支后不要 `merge dev`/`test`。要对齐正式线用 `merge origin/master`。 |
| “一有冲突就 abort，即使是自己刚合过的同文件再合” | 禁止。同人或本次业务文件冲突须在集成分支上解完再推，见核心原则 7。 |
| “不同人冲突在业务文件上也 abort 停问” | 禁止。只有**非本次业务文件且不同人**才 abort；业务文件即使作者不同也要解完。 |
| “同人冲突就整文件 checkout --ours 省事” | 禁止。本需求文件可偏特性分支；菜单/路由/公共配置必须合并两侧，勿丢集成分支已有条目。 |
| “在特性分支上 pull origin dev 拿最新联调代码” | 禁止。同上，会把并行联调整棵树吃进特性线。 |
| “drug-flow 的 txy Job 也能部署” | 禁止。那是 master/main。 |
| “两个 Job 都像，都点一次” | 禁止。多个匹配就停下问。 |
| “菜单序号应该还是 1 和 2” | 项目和分支按屏幕上的名称选 `chat-socket` 和目标分支。第一台目标服务器已确认是 `2) 192.168.0.42`。随后「以上信息是否正确？(y/n)？」答 `y`（「所有服务器」仍显示 `192.168.0.70` 时也答 `y`）。「是否继续部署到其他服务器？(y/n)？」答 `y`，不要答 `yes`。按 `references/chat-socket.md` 执行，不要再停下来问。 |

## Red Flags — 立刻停下

- 对 `dian-ysb-admin`、`shoppc`、`scm-admin` 打开 Jenkins 构建
- 对 `chat-socket` 触发 Jenkins，或在非 `ceshi42` 上执行 `dcmn`
- 对 `xxl-executor` 触发 Jenkins，执行 `dcmn`，或在非 `ceshi42` 上执行 `dboot.sh`
- `build_type` 不是 `deploy`，或 Job 名以 `txy-` 开头、含 `tokentest`
- 非本次业务文件且不同人冲突却强行解完并推送测试分支或仍部署
- 同人或本次业务文件冲突却 `merge --abort` 停下不解决（本应在集成分支解完再推）
- 有可提交改动却不提交就推送
- 提交密钥、`.env` 或构建产物
- force push、reset、clean
- 当前分支是 `master` / `main` 仍去合并
- 在特性分支上 `merge` / `pull` 集成分支（`dev` / `test`），包括在集成分支上解完冲突后「顺手同步回 feat」

## 输出

每个仓库用这组字段汇报：项目、目录、原分支、提交结果（无改动 / hash / 失败原因）、测试分支、推送结果、合并结果、部署方式（无 / Jenkins Job 与构建号 / dcmn / dboot）、失败原因。全部仓库结束后停，不要流转 TAPD。
