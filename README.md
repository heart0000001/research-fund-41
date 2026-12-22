# 科研项目经费与成果管理系统

第 41 题课程设计。Java Swing 桌面端和 MySQL 数据库覆盖申报、立项、预算、报销、进展、验收、成果及统计预警。

## Windows 快速运行

1. 安装 Windows x64 的 Java 21 或以上，将 Java 加入 PATH，或设置 `JAVA_HOME`。源码构建需要完整 JDK。运行带已编译 JAR 的交接包只需 Java 运行环境。
2. 完整解压后双击 `启动演示.cmd`。首次运行会准备 MySQL 8.0.46 和 Connector/J 9.6.0。若 MySQL 提示缺少运行时 DLL，安装 Microsoft Visual C++ x64 运行库。
3. 在启动窗口查看账号和本机生成的密码。负责人 owner 可以查看 P001 和录入报销，财务 finance 审核、入账并查看执行率。科研管理员 admin 办理立项与验收，专家 expert 提交评审意见，catalog 维护基础目录。

演示数据默认存放在 `%LOCALAPPDATA%\ResearchFund41`，重启后保留。首次初始化约需数十秒，下载时间另计。MySQL 只监听 `127.0.0.1:33342`，关闭 Swing 后由启动脚本关闭数据库。请将启动窗口留到应用退出。

```powershell
# 随交接包附有 JDBC 驱动。另备官方 MySQL ZIP 即可离线准备数据库。
.\启动演示.cmd -MySqlZip "C:\Downloads\mysql-8.0.46-winx64.zip"

# 默认端口被占用时选一个空闲端口。
.\启动演示.cmd -Port 33343

# 用新的演示目录运行 SQL 验收和实际 Swing 报销流程。
.\启动演示.cmd -Verify -StateDir "$env:TEMP\rf41-verify-01" -Port 33343
```

MySQL 8.0.46 Windows 版在含中文的安装路径下可能启动失败。可把官方 ZIP 解压到只含 ASCII 字符的路径，再传入 `-MySqlHome`。默认数据路径含非 ASCII 字符时，可用 `-StateDir` 指定只含 ASCII 字符的新目录。启动失败时查看演示目录下的 `mysql-init.log` 或 `mysql-server.log`。

## 维护入口

- `06 数据库设计与实施/research_fund.sql` 是空实例的正式建库、授权和样例脚本，只初始化一次。`verify_research_fund.sql` 写入专用验收夹具。
- `07 桌面系统设计与实现/src/main/java/rf` 是 Java 源码。修改后执行同目录的 `build.ps1`，再运行根目录的演示入口。
- `demo.ps1` 负责演示库的准备、启动、账号配置及关闭。账号与连接配置由本机生成，适用于个人开发和演示。

依赖下载地址见 [MySQL Community 8.0.46 Windows x64](https://cdn.mysql.com/Downloads/MySQL-8.0/mysql-8.0.46-winx64.zip) 和 [MySQL Connector/J 9.6.0](https://repo.maven.apache.org/maven2/com/mysql/mysql-connector-j/9.6.0/)。

本项目源码采用 [MIT 许可证](LICENSE)。
