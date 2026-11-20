# XXL-JOB 管理台 — 页面备忘

仅在执行 `/xxl-execute-add` 且 `SKILL.md` 中的填表说明不够用时阅读本文件。

## 列表页

- 路径一般为 `/xxl-job-admin/jobinfo`，`jobGroup` 查询参数锁定执行器。
- 常见顶栏按钮：**新增**。
- 行内 **操作** 下拉常含：编辑、**启动**、停止、删除、执行一次、查看日志等。本 skill 在 tjadmin 上只用 **启动**。

## 新增页常见字段（BEAN 模式）

不同版本文案略有差异，按标签模糊匹配：

- **调度类型**：CRON（默认）
- **Cron**：cron 表达式
- **运行模式**：BEAN
- **JobHandler**：Spring Bean 名称，与执行器代码中 `@XxlJob("...")` 一致
- **任务参数**：通常留空，除非用户另有说明
- **负责人** / **报警邮件**：见 SKILL 默认值

保存成功通常会关闭弹窗或回到列表，并出现成功提示。

## 登录

- tjadmin：`tjadmin.ysbdev.cn`
- jadmin：`jadmin.ysbang.cn`

与 release-manager、Jenkins 等系统的登录互不保证；每个域名可能需要单独登录一次。