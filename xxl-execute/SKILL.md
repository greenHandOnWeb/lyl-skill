---
name: xxl-execute-add
description: >-
  Use when the user explicitly invokes `/xxl-execute-add` to create XXL-JOB
  scheduled tasks on tjadmin (test) and jadmin (prod) job groups, and start the
  task on tjadmin. Collects job description, cron, JobHandler, author, and
  alarm email when not already in context.
disable-model-invocation: true
version: 1.0.1
---

# XXL-JOB 新增定时任务

## xxl 任务是什么

本 skill 里的 **xxl 任务** = 在 **XXL-JOB 调度中心** 为 **scm 相关执行器** 登记的一条 **BEAN 模式定时任务**：按 Cron 触发，由执行器里 `@XxlJob` 的 **JobHandler** 跑业务逻辑。

| 概念 | 本次固定取值 |
|---|---|
| 调度中心（测试） | tjadmin → `jobGroup=7` |
| 调度中心（生产） | jadmin → `jobGroup=11` |
| 与代码的关系 | JobHandler 名须与 `xxl-executor`（等）里 `@XxlJob("…")` 一致 |
| 做完默认动作 | 测试、生产各 **新增** 一条；**仅 tjadmin 点启动** |

不是 Jenkins Job、不是发版申请，也不是在服务器上跑 `dboot.sh`（那是 `/test-build` 里部署执行器）。

## Overview

`/xxl-execute-add` 在两家 XXL-JOB 管理台各新增一条定时任务，并在 **tjadmin（测试）** 上执行一次**启动**。显式调用即执行授权。不要改走 Jenkins、发版系统或 `test-build`。

**Violating the letter of the rules is violating the spirit of the rules.**

## When to Use

- 用户输入 `/xxl-execute-add`
- 用户要在 XXL-JOB 上新增定时任务，并点名 tjadmin / jadmin

**不要用**：仅查询任务、改 Cron、删任务、只在一个环境操作（除非用户明说只做一个环境）。

## 先收集参数

缺任何必填项就停下来问，不要打开页面，不要替用户编造。同一次消息或当前对话里已经给齐的项**不要再问**。

| 字段 | 必填 | 默认值 |
|---|---|---|
| 任务描述 | 是 | — |
| Cron | 是 | — |
| JobHandler | 是 | — |
| 负责人 | 否 | `李艳兰` |
| 报警邮件 | 否 | `liyanlan@ysbang.cn` |

用户只说了部分字段时，只补问缺的；可选字段未提及时直接用默认值，不要为默认值再停一轮。

## 环境与会话页

用 **Google Chrome**（Playwright `user-playwright` 或 `cursor-ide-browser`）。每次点击前先 `browser_snapshot`，按快照里的可见文案操作。不要用坐标盲点。

| 环境 | 列表页 URL（已带执行器） |
|---|---|
| tjadmin 测试 | `https://tjadmin.ysbdev.cn/xxl-job-admin/jobinfo?jobGroup=7` |
| jadmin 生产 | `https://jadmin.ysbang.cn/xxl-job-admin/jobinfo?jobGroup=11` |

两个环境可能是不同登录态。落在登录页时停下，请用户在**当前这个浏览器标签**里完成登录；不要索要、保存或代填密码。用户确认已登录后，确认已进入对应 `jobinfo` 列表再填表。

执行器由 URL 的 `jobGroup` 决定，不要改选别的执行器。

## 新增任务（两个环境各做一遍）

对每个环境：打开上表 URL → 新增 → 填表 → 保存 → 回到列表能搜到刚建的任务。

### 打开新增

在任务列表页点 **「新增」**（或等价按钮）。不要点导入、GLUE 等与新增无关的入口。

### 填表

只改下面列出的项；其余表单项**保持页面默认**，不要擅自改路由策略、阻塞策略、子任务、失败重试次数等，除非页面校验不通过必须填。

| 表单项（标签大致含这些字） | 填入 |
|---|---|
| 任务描述 / 描述 | 用户给出的任务描述 |
| Cron | 用户给出的 Cron |
| 运行模式 | 保持或选 **BEAN**（页面默认已是 BEAN 则不动） |
| JobHandler | 用户给出的 JobHandler |
| 负责人 | 负责人，默认 `李艳兰` |
| 报警邮件 | 报警邮件，默认 `liyanlan@ysbang.cn` |

填完后点 **「保存」**（或「提交」）。出现校验错误时读页面原文，修正上述字段或向用户要缺失项，不要猜。

### 顺序

1. **tjadmin** 先完整走完：新增 → 保存成功。
2. **jadmin** 再同样新增 → 保存成功。
3. 仅在 **tjadmin** 上对刚创建的任务点 **「启动」**（列表「操作」里的启动，或等价入口）。jadmin **不要**启动，除非用户另行要求。

若列表有多页，用任务描述或 JobHandler 筛选/翻页，确认新任务存在后再在 tjadmin 上启动。

## 启动（仅 tjadmin）

在 tjadmin 列表找到刚新增的行，在 **操作** 中选 **启动**。若弹出确认框，读全文后点确定。不要对 jadmin 执行启动。

启动后根据页面提示判断成功或失败，把原文摘要写入最终汇报。

## 合理化借口对照

| 借口 | 现实 |
|---|---|
| “Cron 大概差不多，先随便填” | 禁止。必须用用户给的 Cron。 |
| “JobHandler 和类名一样就行” | 禁止。必须用用户给的 Handler。 |
| “生产环境也顺手启动一下” | 禁止。只启动 tjadmin。 |
| “登录页用记得的密码填进去” | 禁止。让用户在当前浏览器登录。 |
| “执行器换成别的 group 更通用” | 禁止。必须用 URL 里的 jobGroup 7 / 11。 |
| “没 snapshot 直接点新增” | 禁止。先 snapshot 再点。 |

## Red Flags — 立刻停下

- 必填三项（描述、Cron、JobHandler）任一缺失且用户未补
- 未登录却在代填账号密码
- 保存失败且无法从页面弄清原因
- 用户明确要求只做一个环境（则只做该环境，且仍默认仅在 tjadmin 启动 — 若只做 jadmin 则不要启动，并说明）

## 输出

全部步骤结束后**必须**用下面模板完整贴出，不要只写「已完成」。若某步失败，仍按模板填，结果写失败原文，不要把失败写成成功。

```markdown
## xxl 任务清单

| 项 | 值 |
|---|---|
| 任务描述 | … |
| Cron | … |
| JobHandler | … |
| 负责人 | … |
| 报警邮件 | … |

| 环境 | jobGroup | 新增 | 启动 |
|---|---|---|---|
| tjadmin 测试 | 7 | 成功 / 失败（原文） | 已启动 / 未执行 / 失败（原文） |
| jadmin 生产 | 11 | 成功 / 失败（原文） | 未启动（默认） |

- 列表页：tjadmin … / jadmin …
- 备注：任务 ID、停在哪一步、页面提示等（有则写）
```