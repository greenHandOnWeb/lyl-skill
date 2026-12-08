# es 测试部署（飞书《ES 创建索引部署指引》）

来源：https://ysbangrnd.feishu.cn/wiki/Er2ywTrtmikQswkNWMQceMVInxf  
只在 `es` 的 `test` 分支已含本次改动并已推送之后执行。不要打开 Jenkins。禁止对正式/prod 集群动手，除非用户明确要求正式。

飞书需登录时停下等用户完成后再继续。

## 测服 / 正式入口（飞书原文）

### 测服（脚本机 192.168.0.42）

```shell
cd /opt/tools/elasticsearch/logstash2
```

JumpServer：`http://192.168.0.96/luna/` → 连 `ceshi42`（`192.168.0.42`）→ SSH / Web CLI。  
登录若跳到 JumpServer：用户名 `liyanlan`，密码 `liyanlan@ysb1`。

### 正式（脚本机 192.168.1.54）

```shell
cd /opt/tools/logstash_deploy/
```

（正式仅当用户明确要求时使用；本 skill 默认测服。）

## 执行部署脚本（飞书原文）

在脚本目录下：

```shell
# master 分支
sh deploy_start_v2_auth.sh

# test 分支
sh deploy_start_v2_auth_test_branch.sh
```

**测服必须用 `deploy_start_v2_auth_test_branch.sh`**，不要用 master 那条。

网页连跳板机、重建索引等耗时可挂 screen（飞书原文）：

```shell
screen -S es0715          # 名字可随便起
sh deploy_start_v2_auth.sh   # 或 test 分支脚本
# Ctrl+A+D 从 screen 出来，可关网页
screen -r es0715          # 回来看状态
```

## 交互步骤（飞书原文 3–13）

脚本拉起后按提示操作（序号以屏幕为准；下列为飞书文档步骤与举例）：

3. **选择部署的 ES 集群**（示例菜单）：
   - `1) ysb-es8-bdm`　`3) ysb-es8-goods`　`5) ysb-es8-order`
   - `2) ysb-es8-common`　`4) ysb-es8-log`　`6) ysb-es8-pms`
4. 举个栗子：选择集群后输入对应序号（文档示例曾写选 ysb-es 输入 `1`）。  
   实际按**本次改动路径** `configs/<cluster>/logstash-configs-seed/<index>/` 选集群（如 store → `ysb-es8-common` → 常见为 `2`）。
5. **请选择索引**
6. 举个栗子：选择索引后输入对应序号（文档示例：`wholesale_drug_tag` 输入 `9`）。  
   实际按本次 index 文件夹名选（如 `store`）。
7. **跟进提示确认配置项是否正确**；确认无误，输入 `y`
8. **根据本次需求，选择要执行的操作**（脚本菜单）：
   - `1. 更新索引`
   - `2. reindex`
   - `3. 创建索引`
9. 举个栗子：文档演示创建索引输入 `3`。  
   **加 mapping 字段 / 改 SQL 投影 → 选 `1` 更新索引**，不要误选 `3`。
10. **检查 mapping 是否正确**
11. **等待索引创建完成**（创建索引流程；更新索引则按脚本提示等待 mapping/配置更新）
12. 索引创建完成，输入 `y`：执行重启 logstash 等操作；有时启动较慢，**超过 4 分钟则需要人工检查**
13. **检查**：mq 是否有阻塞；logstash 每分钟同步是否正常；查询流量是否切换正常；别名是否修改正确；原别名是否清除  
    MQ 示例（飞书）：http://192.168.1.103:15672/#/queues

每次只发一个答案，等下一条提示再发。菜单序号与文档举例不一致时，**以屏幕上的名称选**，不要死记示例数字。

## 与 `/test-build` 的衔接

1. 先把本次改动推进 `origin/test`（用户要求 cherry-pick 时只用 cherry-pick）。
2. 再按上文飞书步骤在 **192.168.0.42** 上跑 **`deploy_start_v2_auth_test_branch.sh`**。
3. 汇报：项目 `es`、`test` tip、脚本机、所用脚本名、选中的 cluster/index/操作序号、终端结果摘要。

## 禁止

| 借口 | 现实 |
|---|---|
| “测服也跑 `deploy_start_v2_auth.sh`（master）” | 禁止。测服用 `deploy_start_v2_auth_test_branch.sh`。 |
| “es 找 Jenkins Job” | 禁止。无 Jenkins；走本文件飞书流程。 |
| “加字段直接创建索引（选 3）” | 禁止。加字段选 **1. 更新索引**。 |
| “飞书没打开 / 没登录也能蒙着部署” | 禁止。指引与登录阻塞时等用户。 |
| “正式机 192.168.1.54 随便先登” | 禁止。默认测服 42；正式需用户明示。 |
