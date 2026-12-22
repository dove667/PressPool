## Part 1 · Requirements & Conceptual Design

**第一位同学，5 min**

|页码|标题|主要内容|时间|
|---|---|---|--:|
|1|APEC Press Pool|封面及成员介绍|15s|
|2|Background & Motivation|APEC 新闻素材共享机制、传统管理方式的问题|45s|
|3|User Requirements|四类用户及其功能需求|50s|
|4|Business Rules|作品与版本、署名与审核、素材来源、授权有效期|50s|
|5|Entity–Relationship Model|完整 ER 图，介绍主要实体及其联系|60s|
|6|Key Modeling Decisions|关联实体、弱实体、递归多对多、三元关系、IS-A|80s|

第 5 页展示全局模型，第 6 页放大局部结构，解释为什么这样建模。

## Part 2 · Logical & Physical Design

**第二位同学，5 min**

|页码|标题|主要内容|时间|
|---|---|---|--:|
|7|Relational Schema|ER 模型到 12 张关系表的映射|50s|
|8|Keys & Referential Integrity|复合主键、候选键、外键与引用完整性|50s|
|9|Functional Dependencies|用现有关系表说明函数依赖|45s|
|10|Database Normalization|结合实际字段说明 12 张表如何满足 1NF、2NF、3NF|65s|
|11|Database Implementation|MySQL 表定义、数据类型、约束及索引|40s|
|12|Trigger Design|子类型一致性、版本溯源防环、授权时间检查|50s|

这里我建议**单独用两页讲规范化**。先展示冗余和依赖关系，再展示分解后的关系模式。这部分最能体现数据库理论的掌握程度。

## Part 3 · Queries & Application

**第三位同学，5 min**

|页码|标题|主要内容|时间|
|---|---|---|--:|
|13|Sample Dataset|12 张表、124 条记录、边界测试数据|25s|
|14|Join & Aggregation Queries|Q1 署名查询、Q2 活动统计、Q6 工作量分析|45s|
|15|Recursive Source Tracing|Q5 递归 CTE、三层溯源、七个源文件|45s|
|16|Publication Rights Queries|Q3、Q4、Q7，时间过滤、子查询与精确授权匹配|45s|
|17|Web Application|系统架构、查询界面、数据录入界面|20s|
|—|**Live Demo**|**切换至网页，实际操作**|**100s**|
|18|Project Summary|项目成果、15 项完整性检查、局限性|20s|

### Live Demo 流程

直接使用现有网页，不专门制作操作步骤 PPT。

1. **SQL Explorer**：运行 Q7，得到 `1, 1, 1, 0`。
2. **Rights Desk**：组合筛选 Pacific News + Television，得到 3 条有效授权。
3. **New Grant**：为原图新增电视播放授权，结果增加至 4 条。
4. **SQL Explorer**：重新运行 Q7，得到 `1, 1, 1, 1`。

时间允许再演示一次重复插入被拒绝。

---

## 整体结构

|部分|页数|时长|重点|
|---|--:|--:|---|
|Conceptual Design|6|5 min|业务分析与 ER 建模|
|Logical & Physical Design|6|5 min|关系模型、规范化与实现|
|Queries & Application|6|5 min|SQL 查询与实际应用|
|**合计**|**18**|**15 min**|