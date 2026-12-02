---
name: branch-update
description: >-
  Use when the user explicitly invokes `/branch-update` for the current
  repository, the selected worktree, or a named project and branch.
disable-model-invocation: true
version: 1.2.0
---

# 用 master 更新分支并推送

## Overview

`/branch-update` 只做两件事：确认项目和分支，把 `origin/master` 合进该分支并推送到远端。显式调用就是执行授权。不要改走 `/merge-add`、`/test-build`、`/master-deploy-url`，不要提 MR，不要打开 Jenkins，不要问「要不要推送」。

**不必先有该分支的 worktree**：本地或 `origin/<分支>` 已有目标分支即可更新；没有专属 worktree 时在项目主仓 `switch` 后合并推送。

**Violating the letter of the rules is violating the spirit of the rules.**

## When to Use

- 用户输入 `/branch-update`

**不要用**：创建分支或 worktree、提 MR、发版申请、把特性分支合进 `test` / `dev`、把分支合进 `master`。

## 先收集参数

项目和分支分开定。用户这次写明的项优先；没写的用下面的默认，能确定就不要问。不要 `fetch`、不要合并、不要推送、不要替用户编造。更早的其它话题里出现过的名字不算已给。当前仓库和选中的 worktree 算。

**项目名**

- 用户写了项目名：用写的。可以多个。
- 没写，且当前工作区是 Git 仓库（主工作区或链接 worktree）：用 `origin` URL 去掉 `.git` 后的 basename。没有 `origin` 时用主工作区目录名。这就是项目名，不要再问。
- 都没有：问项目名。

worktree 目录名常带分支后缀，不要拿目录名当项目名。

**分支名**

- 用户写了分支名：用写的。用户说「当前分支」时，用当前工作区 `HEAD`。
- 没写，且当前工作区是一条**链接 worktree**（`git rev-parse --git-dir` 与 `--git-common-dir` 指向不同目录）：用这条 worktree 的 `HEAD`。项目名同时按上一条确定。两项都不要问。
- 没写，且当前是主工作区：停下来问分支。不要擅自用主工作区的 `HEAD`。
- 当前工作区不是 Git 仓库，分支也没写：和项目名一起问。

多个项目只来自用户点名。没点名时只处理当前这一个仓库。点了多个项目却没写分支名时，分支仍要问；选中的 worktree 只代表它自己那个项目。

## 定位仓库

别的仓库即使有同名分支也不要动。每个项目独立做，一个失败不影响下一个，但失败的项目不得推送。

1. 项目来自当前工作区，或当前根目录的 `origin` basename 与项目名一致 → 用当前根目录。链接 worktree 就在这条 worktree 里做，不要改去主工作区。
2. 否则先用 `E:/work/<项目名>`，没有再看 `E:/work/end/<项目名>`，且必须是 Git 仓库。worktree 文件夹可以带后缀，认的是 origin basename。
3. 仍找不到 → 该项目停止，向用户要路径。不要全盘搜索。

分支就是这条 worktree 的 `HEAD` 时，不要 `switch`。用户另外给了分支名时：

1. 先用 `git worktree list` 找**已经检出**该分支的目录；找到就在那个目录做，不要为「没有 worktree」停下来。
2. **没有**专属 worktree 也正常：在该项目主仓（步骤 1–2 锁定的目录）执行。工作区干净、且不是 detached HEAD 时 `git switch <分支>`；本地没有但 `origin/<分支>` 有，则 `git switch -c <分支> --track origin/<分支>`。
3. 仅无关未跟踪文件、且不挡住 `switch` / `merge` 时，可继续（不要只因「没有 worktree」或「仅有无关 ??」就停）。有已跟踪未提交改动、`switch` 冲突、本地与远端都没有该分支、或对不准目录 → 该项目停止。不要改用别的分支，也不要新建分支。

目标分支是 `master` / `main`，或 detached HEAD：该项目停止。不要在 `master` 上合并 `master`，也不要推送 `master`。

## 用最新 master 更新该分支并推送

在上一步锁定的目录执行。开始时记录分支名，结束时必须仍在这个分支上。

1. `git status --porcelain=v1 -b`。有**已跟踪**未提交改动 → 停止并列出，不提交、不 stash、不合并。仅无关未跟踪（`??`）且不挡住合并时可继续。密钥、`.env`、构建产物同样不要提交。
2. `git fetch origin master`。没有 `origin/master` → 停止，不要改用 `main`，不要新建 `master`，不要检出本地 `master` 再 pull。
3. `git merge origin/master --no-edit`。
4. `Already up to date` 算成功。出现冲突：不要选边、不要 `--abort`（留给用户在当前合并中处理），不要推送。列出冲突文件后停止。
5. 合并成功后推送：`git push -u origin HEAD`。远端已是最新算成功。禁止 `--force`、`--force-with-lease`、`--no-verify`。禁止 `rebase`。禁止 `git merge` 进本地 `master`，禁止推送 `master`。推送被拒绝 → 停止。

## 合理化借口对照

| 借口 | 现实 |
|---|---|
| “人在仓库里还要再问项目名” | 禁止。当前仓库就是项目名。 |
| “选中了 worktree 还问分支或项目” | 禁止。这条 worktree 的 HEAD 是分支，origin basename 是项目。 |
| “人在主工作区里，分支也不用问” | 主工作区只确定项目。分支没写、也没说当前分支时，仍要问。 |
| “顺手提一条 MR” | 禁止。推送后结束。提 MR 是 `/merge-add`。 |
| “rebase 到 master 更干净” | 禁止。只 `merge origin/master`。 |
| “本地 master 先 checkout 再 pull” | 禁止。用 `origin/master`，不要检出 `master`。 |
| “冲突我帮你用 ours 解掉” | 禁止。列出冲突文件并停止，不要推送。 |
| “分支不存在，从 master 新建再推” | 禁止。停下说明。建分支是 `/worktree-add`。 |
| “推送被拒，force push 对齐” | 禁止。 |
| “顺手合进 test / dev，或做发版” | 禁止。给出推送结果后结束。 |
| “没有该分支的 worktree，先停下问” | 禁止。有本地/`origin` 分支就在主仓 switch 后更新。 |

## Red Flags — 立刻停下

- 当前仓库已能确定项目，或选中的链接 worktree 已能确定分支和项目，仍停下来问
- 分支本地或 `origin` 已有，却因「没有专属 worktree」停下来不更新
- 主工作区上分支没写，也不问就拿 `HEAD` 去合并
- 分支名或项目名按上面的规则仍缺失，且用户未补
- 目标分支是 `master` / `main`，或 detached HEAD
- 有已跟踪未提交改动仍去 merge
- 合并冲突后仍 push
- force push、rebase、`--no-verify`、stash、提交
- 没有 `origin/master` 仍用 `main`
- 推送 `master`，或去提 MR、打开 Jenkins

## 输出

每个项目一块。失败也按模板填，不要把失败写成成功。

```markdown
## 用 master 更新分支

| 项 | 值 |
|---|---|
| 项目 | … |
| 目录 | … |
| 分支 | … |
| 合并 origin/master | 已是最新 / 已合并 / 冲突（文件） / 失败（原文） |
| 推送 | 成功 / 已是最新 / 未推送 / 失败（原文） |

- 备注：冲突文件、分支不存在、工作区不干净等（有则写）
```
