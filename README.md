# WMS Platform

底层平台仓库（受保护，少数人写权限）。

## 包含项目（5 个）

| 项目 | 职责 |
|------|------|
| Wms.Core.Domain.Shared | Result / Enums / Constants / IAuditable / IUnitOfWork |
| Wms.Core.Domain | 领域实体（按 Bounded Context 子目录划分） |
| Wms.Core.Application.Contracts | Ports 接口（纯接口，零实现） |
| Wms.Core.Application | DTOs、Jobs、请求/响应模型、IFlowDbContext |
| Wms.Core.Engine | FlowContext、IFlowEngine、25 节点处理器、库位分配规则 |

## 不包含（留项目层）

- Wms.Core.Infrastructure（DbContext、Repositories、Services 实现）
- Wms.Core.WebApi（Controllers、Middleware、Program.cs 宿主）
- Wms.Core.Logging（尚未抽取，IInterfaceLogStore 待新建）
- Wms.Core.Customer.XXX（客户定制模块）

## 依赖方向

```
project.Infrastructure → platform.Engine → platform.Application
                                          → platform.Application.Contracts
                                          → platform.Domain
                                          → platform.Domain.Shared
```

## 打包

```powershell
.\pack.ps1 -Version 1.0.0
```

产出在 `artifacts/`：5 个 DLL（源码内嵌，无独立 PDB）+ version.json。

## 同步到项目层

项目层用 `sync-platform.ps1` 把 artifacts 同步到项目层的 `lib/platform/` 目录。详见项目层仓库的 sync 脚本。

## 版本

当前版本见 [PLATFORM_VERSION.txt](PLATFORM_VERSION.txt)。

## 相关文档

- [WMS 底层封装与平台-项目分离方案.md](../Wms.Net8/docs/WMS底层封装与平台-项目分离方案.md)（主方案）
- 附录 A：Phase 0 执行记录
- 附录 B：Phase 0 后新增模块评估
- 附录 C：Phase 1 执行记录（Domain.Shared）
- 附录 D：Phase 2 执行记录（Application.Contracts）
- 附录 E：Phase 3 执行记录（Engine）
- 附录 F：Phase 4 执行记录（物理仓库分离）

## 底层改动工作流

底层维护者改完代码后：

1. 在 wms-platform 目录运行 `.\pack.ps1`（重新编译 + 收集 DLL 到 artifacts/）
2. 在项目层目录运行 `.\sync-platform.ps1`（同步 artifacts 到项目层 lib/platform/）
3. 项目层验证编译 + 运行时
4. 验证通过后，在 wms-platform 提交底层代码 + artifacts：
   ```bash
   git add src/ artifacts/
   git commit -m "feat: update XXX"
   git push
   ```
5. 在项目层提交 csproj 或相关改动（如果有）

**artifacts/ 入库策略**：每次底层改动都 commit artifacts/ 全部 DLL。
代价：git 仓库逐渐增大（~900KB/次）。符合"底层较少改"约束。
