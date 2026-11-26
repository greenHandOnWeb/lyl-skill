# Jenkins scm 测试部署

只在测试分支已经推送成功之后执行。账号只用于登录这个 Jenkins。

- 入口：`http://192.168.0.163:32000/view/scm/`
- 用户名：`test`
- 密码：`ysb@123`

## 登录

用浏览器打开入口。若落在登录页，填入上面的用户名和密码并提交。登录后地址应回到 `/view/scm/`。

后续 API 都在这个已登录页面里用同源 `fetch` 调用，这样会带上会话。不要用仓库里的 Jenkinsfile 猜参数。

## 已知项目 → Job 对应（优先）

项目名取自仓库文件夹名或 `origin` basename（去掉 `.git`）。命中下表则**直接用该 Job**，不再走模糊匹配；仍须确认该 Job 存在、未 disabled、默认 `branch=test`。

| 项目名 | Jenkins Job | origin 参考 |
|---|---|---|
| `admin` | `scm-admin-test` | `…/php/admin.git` |
| `admin-web` | `scm-admin-web-test` | `…/php/admin-web.git` |
| `admin-java` | `scm-admin-java-test` | `…/oms/scm/admin-java.git` |
| `scm-setting` | `scm-setting-test` | `…/oms/scm/scm-setting.git` |

用户若当场指定了 Job 名，以当场指定为准，并可按同样格式把新对应补进本表。

注意：`scm-admin-php-test` 的 `GitUrl` 也指向 `php/admin.git`，但**不要**选它；`admin` 固定用 `scm-admin-test`。`scm-admin-java-others-test` 指向 `admin-java-others.git`，**不要**选它；`admin-java` 固定用 `scm-admin-java-test`。

## 选择 Job

若已知对应表未命中，再按下面规则匹配：

1. `GET /view/scm/api/json?tree=jobs[name,color]`
2. 丢掉 `color` 含 `disabled` 的 Job，丢掉名称以 `txy-` 开头或包含 `tokentest` 的 Job。
3. 对其余 Job 读取：

```text
GET /job/<job>/api/json?tree=property[parameterDefinitions[name,defaultParameterValue[value]]]
```

4. 只保留默认参数 `branch` 为 `test` 的 Job。
5. 用当前仓库 `git remote get-url origin` 得到远程地址。一个 Job 算命中，只要下面任一成立：
   - `gitlab_project` 等于项目名
   - `GitUrl` 与 `origin` 指向同一仓库（忽略末尾 `.git` 和协议/主机写法差异，比路径）
   - `GitUrl` 的路径 basename 等于项目名
   - Job 名等于 `<项目名>-test` 或 `scm-<项目名>-test`
6. 远程地址能对上时，只保留远程地址命中的 Job。
7. 恰好一个：用它。零个或多个：停止并列出候选，不要构建。

## 触发

1. 读取参数模板，优先 `GET /job/<job>/lastSuccessfulBuild/api/json?tree=actions[parameters[name,value]]`。没有成功构建则用上一步的默认参数。
2. 在模板上覆盖：
   - `branch` = `test`
   - `build_type` = `deploy`
   - `rollback_tag` 置空（该参数存在时）
   - Job 定义了 `deploy_branch` 时，设为 `test`
3. 其余参数保持模板原值，包括 `harbor_project`、`gitlab_project`、`namespace`、`GitUrl`、`rules`。
4. 取 crumb：`GET /crumbIssuer/api/json`，得到 `crumbRequestField` 与 `crumb`。
5. `POST /job/<job>/buildWithParameters`，`Content-Type` 为 `application/x-www-form-urlencoded`，header 带上 crumb。请求体是上一步的全部参数。
6. 用返回的队列地址查一次 `api/json`，取出构建号和构建 URL。查不到构建号时，回报队列地址。
7. 不等待构建结束，除非用户另外要求跟踪。403 时重新登录并重试这一次；第二次仍失败就停止。不要改成点击页面上的 Build Now。
