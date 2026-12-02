---
name: worktree-add
description: >-
  Use when the user explicitly invokes `/worktree-add` to add a named branch
  and sibling git worktree for one or more projects under a root path
  (default E:/work). If that branch already has a worktree, leave it.
disable-model-invocation: true
version: 1.0.0
---

# 从 master 添加 worktree

## Overview

`/worktree-add` 只做一件事：为点名的项目准备同名分支的同级 git worktree。分支还没有时，先取 `origin/master` 最新提交，再从它创建分支和 worktree。这个分支已经检出在某个 worktree 里时，什么都不改。显式调用就是执行授权。不要改走 `/merge-add`、`/ysb-git-dev-mode`，不要问「要不要创建」。

**Violating the letter of the rules is violating the spirit of the rules.**

## When to Use

- 用户输入 `/worktree-add`

**不要用**：把 master 合进已有特性分支、提 MR、部署、在当前脏工作区里 `git switch`、给没点名的仓库批量建分支。

## 先收集参数

缺分支名称或项目名称就停下来问。不要执行脚本，不要 `fetch`，不要搜索磁盘，不要替用户编造。同一次 `/worktree-add` 消息里已经写明的项，以及用户接着为这次命令补充的回复，不要再问。更早的其它话题里出现过的分支名、项目名不算已给。

| 字段 | 必填 | 说明 |
|---|---|---|
| 分支名称 | 是 | 要检出的分支。`master` / `main` / `HEAD` 不行 |
| 项目名称 | 是 | 主仓库目录名，可以多个。不是服务名，不要带分支后缀和时间戳 |
| 项目根路径 | 否 | 没写就是 `E:/work`。只接受一个 |

只缺必填项时，一次问齐所缺的项，并写明根路径默认 `E:/work`、要改可以一起回复。两项都有就不要为了根路径再问。

解析规则：

- 写了「分支」「项目」「根路径」就按标签认。
- 没写标签时：第一个不是 Windows 路径的 token 是分支，后面的 token 是项目名称。含盘符、`\` 或 `\\` 的 token 是根路径。
- `feat/foo` 这种带 `/` 的名字是分支，不是路径。
- 用户说「当前项目」时，项目名用当前工作区主仓库目录名。只是人在某个仓库里，不算已给项目名。
- 「当前分支」不算分支名称。停下来问具体名字。
- 分不清谁是分支、谁是项目，或给了多个根路径：停下来问。不要猜。

## 执行

参数齐了就运行本技能目录里的脚本，一次传入全部项目。不要自己拼 `git worktree`、`git checkout`、`git pull`。脚本退出码不是 0，或有 `RESULT=failed` 时，把失败原文告诉用户并停止。不要换一套 git 命令重试。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "E:/work/lyl-skill/devlopment/worktree-add/scripts/add-worktree.ps1" -Branch "<分支>" -Project "<项目1>,<项目2>" -Root "E:/work"
```

`-Project` 只传一个字符串。多个项目用逗号、顿号或空格分开。不要传 PowerShell 数组，`-File` 收不到。

单个仓库的 fetch 加检出可能要几分钟。这条命令的等待时间设到 10 分钟以上。不要中途再开一条同样的命令。

脚本对每个项目只做下表里的一种动作：

| 情况 | RESULT | 动作 |
|---|---|---|
| 任意 worktree 已检出该分支 | `exists` | 不 fetch、不合并、不新建目录 |
| 本地已有该分支，但没有 worktree | `attached` | 只把现有分支挂到新 worktree，不重置到 master |
| 本地没有、`origin` 已有该分支 | `attached` | 用远端该分支的尖端建 worktree，不从 master 重建 |
| 本地和 `origin` 都没有 | `created` | `fetch origin master`，从 `origin/master` 建分支和 worktree |
| 没有 `origin/master`、仓库找不到、fetch 失败 | `failed` | 停在该项目。不要改用 `main` |

新目录在主仓库同级：`<主仓库父目录>/<主仓库目录名>-<分支斜杠换成横杠>-<MMdd>-<HHmm>`。例如主仓库 `E:/work/end/admin`、分支 `feat/iterate-26-11-late`，目录是 `E:/work/end/admin-feat-iterate-26-11-late-1201-1457`。主工作区在 `master` 上且干净时，脚本才会对它 `merge --ff-only origin/master`。脏、不在 `master`、或不能快进时，不动主工作区，新分支仍然指向 `origin/master`。

找不到项目时脚本会写出查找过的两个路径：`<根>/<项目>` 和 `<根>/end/<项目>`。把这两个路径告诉用户，请用户给主仓库目录名。不要扫描 `E:/work`。

## 合理化借口对照

| 借口 | 现实 |
|---|---|
| “人就在这个仓库里，项目名不用问” | 用户没点名、也没说当前项目，就必须问。 |
| “已有 worktree 落后 master，帮你 merge 一下” | 禁止。`exists` 时什么都不改。合并是 `/merge-add` 的事。 |
| “分支已存在，删掉再从 master 建” | 禁止。已有分支只挂 worktree，不移动尖端。 |
| “仓库没有 master，用 main” | 禁止。停下并说明没有 `origin/master`。 |
| “项目没给，把根路径下所有仓库都建一遍” | 禁止。只处理点名的项目。 |
| “放进仓库里的 .worktrees 更整齐” | 禁止。新目录在主仓库同级，按上面的名字。 |
| “脚本失败了，我改用 git worktree add” | 禁止。汇报失败原文并停止。 |
| “顺手 push、commit，或开始改代码” | 禁止。报告路径后结束。 |
| “fetch 要密码，我填进去” | 禁止。让用户自己完成登录。不要索要、保存或代填密码。 |
| “主工作区脏，先 checkout master 再 pull” | 禁止。不要切换主工作区。新分支从 `origin/master` 创建。 |

## Red Flags — 立刻停下

- 分支名或项目名缺失，仍去跑脚本
- 把 `master` / `main` 当成要创建的分支
- `RESULT=exists` 之后仍 merge、pull、rebase 或新建第二个目录
- 已有分支被重置到 `origin/master`
- 没有 `origin/master` 仍用 `main` 创建
- 扫描根路径下全部仓库
- 脚本失败后改跑自己的 git 命令
- force push、`--no-verify`、stash、提交
- 代填 Git 密码

## 输出

每个项目一块。失败也按这个模板写，不要把 `failed` 写成成功。`MASTER_UPDATE` 只在 `created` 时有意义，其它结果写「不适用」。

```markdown
## worktree

| 项目 | 结果 | 目录 | 分支 | HEAD | 基于 | 主仓库 master |
|---|---|---|---|---|---|---|
| admin | 已新建 / 已挂上已有分支 / 已存在 / 失败 | … | … | … | origin/master 或已有分支 | 已快进 / 已是最新 / 未动（不在 master 或有改动） / 不适用 |

- 备注：失败原文、或已有分支未从 master 重建（有则写）
```

结果对照：`created` 已新建，`attached` 已挂上已有分支，`exists` 已存在，`failed` 失败。
