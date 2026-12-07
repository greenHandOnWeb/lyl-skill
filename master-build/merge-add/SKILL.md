---
name: merge-add
description: >-
  Use when the user explicitly invokes `/merge-add` to merge the latest
  origin/master into a named feature branch and open the GitLab merge request
  for that project and branch on http://remote.ysbang.cn/.
disable-model-invocation: true
version: 1.1.0
---

# 合并 master 并提 MR

## Overview

`/merge-add` 只做三件事：确认项目和分支、把 `origin/master` 合进该分支并推送、在 `http://remote.ysbang.cn/` 为该分支提交指向 `master` 的合并请求，并给出 MR 链接。显式调用就是执行授权。不要改走 `/master-deploy-url`、`/test-build`，不要打开 Jenkins，不要问「要不要提 MR」。

**Violating the letter of the rules is violating the spirit of the rules.**

## When to Use

- 用户输入 `/merge-add`

**不要用**：部署、发版申请、把特性分支合进 `test` / `dev`、合并进 `master` 本地分支、只查询已有 MR 而不更新分支。

## 先收集参数

缺任何必填项就停下来问，不要 `fetch`、不要合并、不要打开页面、不要替用户编造。同一次消息或当前对话里已经给齐的项**不要再问**。

| 字段 | 必填 | 说明 |
|---|---|---|
| 分支名称 | 是 | 要更新并提 MR 的特性分支。用户说「当前分支」时，用当前仓库 `HEAD` 的分支名 |
| 项目名称 | 是 | 仓库名，不是服务名 |
| 合并标题 | 否 | 给了就作为这次 `git merge` 的提交说明。原文使用，不润色、不追加 |

只缺必填项才问。合并标题没给就不要问，也不要编。多个项目没分别给标题，就共用这一条。当前目录刚好是某个仓库、或当前检出了某个分支，**不算**用户已经给了项目名或分支名，除非用户点了名或说了「当前分支」。

## 定位仓库

只处理这一个项目。别的仓库即使有同名分支也不要动。

1. 当前 Git 根目录的文件夹名，或 `origin` URL 去掉 `.git` 后的 basename，与项目名一致 → 用当前根目录。worktree 文件夹可以带后缀，只要 origin basename 是该项目。
2. 否则先用 `E:/work/<项目名>`，没有再看 `E:/work/end/<项目名>`，且必须是 Git 仓库。
3. 仍找不到 → 停下，向用户要路径。不要全盘搜索。

用户给了分支名时，在该项目里用 `git worktree list` 找已经检出这个分支的目录，后续命令都在那个目录执行。有多个或一个都没有：当前仓库是该项目、工作区干净、且不是 detached HEAD 时，可以 `git switch <分支>`；本地没有但 `origin/<分支>` 有，则 `git switch -c <分支> --track origin/<分支>`。工作区不干净、分支不存在、或对不准目录时停下问，不要改用别的分支。

`HEAD` 是 `master` / `main`，或 detached HEAD：停止。不要在 `master` 上合并 `master`。

## 用最新 master 更新该分支

在上一步锁定的目录执行。开始时记录分支名，结束时必须仍在这个分支上。

1. `git status --porcelain=v1 -b`。有未提交改动（已跟踪或未跟踪的项目文件）→ 停止并列出，不提交、不 stash、不合并。密钥、`.env`、构建产物同样不要提交。
2. `git fetch origin master`。没有 `origin/master` → 停止，不要改用 `main`，不要新建 `master`。
3. 用户给了合并标题：`git merge origin/master --no-ff -m "<标题原文>"`。这句原文就是合并提交说明的全部内容。不要加 `--no-edit`，不要改写，不要在后面追加 TAPD 占位或其它句子。`--no-ff` 必须加，否则快进不会生成合并提交，标题就用不上。没给标题：`git merge origin/master --no-edit`，不要加 `--no-ff`，也不要编标题。
4. `Already up to date` 算成功，此时没有新的合并提交，不要改写历史提交的说明。出现冲突：不要选边、不要 `--abort`（留给用户在当前合并中处理），不要推送，不要提 MR。列出冲突文件后停止。冲突时合并提交还没生成，标题还没写上。
5. 合并成功后推送，并让 GitLab 创建 MR（一次推送完成）。没给标题：

```text
git push -u origin HEAD -o merge_request.create -o merge_request.target=master
```

给了标题时，MR 标题用同一句原文：

```text
git push -u origin HEAD -o merge_request.create -o merge_request.target=master -o merge_request.title=<标题原文>
```

禁止 `--force`、`--force-with-lease`、`--no-verify`。禁止 `rebase`。禁止 `git merge` 进本地 `master`。推送被拒绝 → 停止，不提 MR。

6. 从这次 push 的 remote 输出里提取含 `/merge_requests/` 的 `http://remote.ysbang.cn/...` 链接。提取到了就用它，**不要再打开浏览器新建一条**。

## 浏览器补提 MR

仅当第 6 步没有 MR 链接时才打开浏览器（push 显示 everything up-to-date、push option 被忽略、或提示该分支已有开放的 MR 但输出里没有链接）。用 Playwright（`user-playwright` 或 `cursor-ide-browser`）。每次点击前先 snapshot，按可见文案操作。不要用坐标，不要关掉浏览器。

项目路径取自 `git remote get-url origin`：去掉协议、主机、端口和末尾 `.git`。`http://remote.ysbang.cn:9099/php/admin.git` 的路径是 `php/admin`。页面主机固定为 `http://remote.ysbang.cn`（不要带 `:9099`）。origin 主机不是 `remote.ysbang.cn` → 停止。

1. 先打开已有 MR 列表：`http://remote.ysbang.cn/<项目路径>/-/merge_requests?scope=all&state=opened&source_branch=<分支>`。分支名做 URL 编码。
2. 落在登录页，或地址含 `sign_in` / `openid_connect` / 登录 → 停下，请用户在**当前这个浏览器标签**里登录。不要索要、保存或代填密码。用户确认已登录后，从第 1 步重来。
3. 列表里已有源分支是该分支、目标分支是 `master` 的开放 MR → 打开它，用地址栏 URL，不要再新建。
4. 没有则打开新建页：`http://remote.ysbang.cn/<项目路径>/-/merge_requests/new?merge_request[source_branch]=<分支>&merge_request[target_branch]=master`。源分支必须是用户给的分支，目标分支必须是 `master`。页面若改写了这两项，改回去；改不回去就停止。
5. 用户给了合并标题时，标题框改成这句原文，页面预填了别的也要改掉。没给标题且标题为空时，才用该分支相对 `origin/master` 的最新提交标题原文。不要编 TAPD ID，不要勾选删除源分支，不要点「创建并合并」或 Merge。已有开放 MR 时不要新建；若用户给了标题而这条 MR 的标题不是这句原文，把标题改成原文后保存。
6. 点「创建合并请求」或 `Create merge request`。创建后地址应是 `/-/merge_requests/<数字>`。用这个最终 URL。

## 合理化借口对照

| 借口 | 现实 |
|---|---|
| “人就在这个仓库里，项目名和分支不用问” | 用户没给、也没说当前分支，就必须问。 |
| “rebase 到 master 更干净” | 禁止。只 `merge origin/master`。 |
| “本地 master 先 pull 再合” | 禁止。用 `origin/master`，不要检出 `master`。 |
| “冲突我帮你用 ours 解掉” | 禁止。列出冲突文件并停止。 |
| “先提 MR，master 回头再合” | 禁止。合并成功并推送之后才提 MR。 |
| “目标分支写 test / dev，和测试分支一样” | 禁止。目标只许 `master`。 |
| “push option 没回链接，就算提过了” | 禁止。必须拿到含 `/merge_requests/` 的链接；没有就走浏览器。 |
| “已经有一条 MR，再提一条新的” | 禁止。输出已有的那条链接。 |
| “登录页用记得的密码填进去” | 禁止。让用户在当前标签登录。 |
| “顺手做发版申请或部署” | 禁止。给出 MR 链接后结束。 |
| “标题只写进 MR，merge 仍用 --no-edit” | 禁止。给了标题，merge 提交说明就是这句原文。 |
| “没给标题先问一句” | 禁止。可选。没给就 `--no-edit`。 |
| “快进用不了 -m，所以不加 --no-ff” | 禁止。给了标题就必须 `--no-ff -m`。 |
| “标题润色一下或补上 TAPD 占位” | 禁止。原文，不加字。 |
| “Already up to date 仍改写上一次提交的说明” | 禁止。没有新的合并提交就不动历史。 |

## Red Flags — 立刻停下

- 分支名或项目名缺失，且用户未补
- 当前分支是 `master` / `main`，或 detached HEAD
- 工作区有未提交改动仍去 merge
- 合并冲突后仍 push 或提 MR
- force push、rebase、`--no-verify`
- MR 目标分支不是 `master`
- 没有 `/merge_requests/` 链接却汇报成功
- 未登录却代填账号密码
- 用户给了合并标题，merge 仍用 `--no-edit` 或默认 `Merge …` 说明
- 给了标题却没有 `--no-ff`，快进把标题丢掉
- 没给标题却编一条，或改写用户给出的标题

## 输出

结束时用下面模板完整贴出。失败也按模板填，不要把失败写成成功。MR 链接写完整 URL；没创建则写「未创建」并在备注里写停在哪一步。

```markdown
## 合并 master 并提 MR

| 项 | 值 |
|---|---|
| 项目 | … |
| 目录 | … |
| 分支 | … |
| 合并标题 | 用户原文 / 未提供 |
| 合并 origin/master | 已是最新 / 已合并 / 冲突（文件） / 失败（原文） |
| 推送 | 成功 / 已是最新 / 失败（原文） |
| MR | http://remote.ysbang.cn/…/-/merge_requests/… 或 未创建 |

- 备注：登录、冲突、已有 MR 等（有则写）
```
