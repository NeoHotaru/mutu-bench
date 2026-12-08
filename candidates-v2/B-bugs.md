# B 赛道（真实 bug）v2 候选：难题与捆绑题

2026-12-08 检索。窗口：issue 在 2026-09-08 至 2026-12-08 之间新开并修好。全部为实测数据（GitHub API 和本地 git 核对），**没有构建镜像，也没有跑任何测试**；"修复前隐藏测试失败、修复后通过"仍要靠 `harness/task-check.sh` 逐题确认。

## 怎么筛的

1. 用 GitHub GraphQL 扫了 240 个知名的人写项目（Python、JS/TS、Go、Rust、Java、C/C++ 各几十个），拉下窗口内合并的全部 PR 及其文件改动，共 64,446 个 PR（cpython 有一个时间段超过搜索上限 1000 条，略有缺漏）。
2. 机器初筛：PR 关闭了一个窗口内新开的 issue；issue 作者不是修复者；PR 带测试；非测试代码改动 3 个文件以上或 100 行以上（文档、changelog、锁文件不算代码）。人工复筛的 206 个仓库剩 645 个。最后补扫完的 34 个仓库（polars、oxc、gitea、astro、datafusion、webpack、cpython、next.js 等，约 2.2 万个 PR）机器初筛又出 428 个，**没有人工复筛**，需要更多候选时可以从这里接着看。
3. 人工复筛：看 issue 是只写症状还是点了位置，看评审轮数和有没有先前失败的方案，排除需要外部服务、GPU、网络的。
4. **隐藏测试不能依赖修复新起的名字**：脚本提取修复新增的函数、类、方法名，再查新增测试里有没有用到，命中的逐个人工确认。因此淘汰了不少看起来很好的题（见文末"淘汰记录"）。
5. **捆绑题核查**（本地 blobless clone，`git apply --cached` 到临时 index，不检出、不构建）：基准提交取最早一个修复的父提交；检查每个修复的代码补丁单独能否干净应用到基准、几个修复按合并顺序叠加能否全部干净应用（代码和测试分开查）；列出基准到各修复之间改过同一批文件的提交；再读 issue 和 PR 说明，排除"后一个 bug 是前一个修复引入的回归"这种情况（rollup 的一组就是这样被淘汰的）。

说明：表里的构建时间是按项目规模给的经验估计，**没有实测**，以 task-check 记录为准；其余数字都是实测。行数统一指非测试代码的增加加删除行数。Rust 项目的测试常写在源文件里的 `mod tests`，已单独估算并标出。"评审"列是 PR 上提交的 review 数（CR = 要求修改的次数），不含机器人。

## 排名总表

先捆绑题后单题，各自按难度和可构建性排序。

| 排名 | id | 仓库 | issue → 修复 PR | 语言 | 非测试代码 | 难度依据 | 构建 |
|---|---|---|---|---|---|---|---|
| 1 | **BB1 捆绑** | jackson-databind | #6357→#6362，#6397→#6407，#6299→#6454 | Java | 15 文件 / 210 行 | 三个 issue 都只写症状；共 15 个文件 | Maven，注意 SNAPSHOT 依赖 |
| 2 | **BB2 捆绑** | valkey | #4825→#4875，#4950→#4954，#5491→#5492 | C | 7 文件 / 378 行 | #4875 评审 11 次、#5492 评审 11 次含 2 次要求修改 | make 约 2 分钟，TCL 测试 |
| 3 | **BB3 捆绑** | babel | #18369→#18371，#18355→#18490，#18512→#18527 | JS/TS | 14 文件 / 291 行 | 评审 12 次、14 次；三个不同插件 | yarn + jest，约 5 分钟 |
| 4 | **BB4 捆绑** | duckdb | #29381→#29455，#29576→#29620 | C++ | 18 文件 / 591 行 | 13 文件 413 行的错误结果 bug | 完整编译 20 到 30 分钟 |
| 5 | **BB5 捆绑** | rollup | #6642→#6645，#6650→#6651 | TS | 16 文件 / 566 行 | #6651 有 15 个提交、1 次要求修改 | npm，原生解析器要 Rust |
| 6 | **BB6 捆绑** | arrow-rs | #11598→#11771，#11834→#11925 | Rust | 3 文件 / 约 552 行（另有约 790 行内联测试） | #11771 评审 13 次、27 条评论 | cargo 约 10 分钟 |
| 7 | S1 | nushell | #19051→#19052 | Rust | 7 文件 / 722 行 | 只写症状；改动大 | cargo 10 到 15 分钟 |
| 8 | S2 | poetry | #11262（+#11300）→#11301 | Python | 2 文件 / 217 行 | 之前另有方案 #11264 未被采用；评审 4 次 | 纯 Python |
| 9 | S3 | sympy | #30976→#30986 | Python | 3 文件 / 287 行 | 之前另有方案 #30978；只写症状 | 纯 Python |
| 10 | S4 | astropy | #20777→#20884 | Python | 2 文件 / 258 行 | 替代了先前的 #20779；1 次要求修改 | C 扩展约 5 分钟 |
| 11 | S5 | celery | #11088→#11101 | Python | 1 文件 / 105 行 | 21 个提交、2 轮要求修改 | 纯 Python |
| 12 | S6 | etcd | #22633→#22634 | Go | 3 文件 / 141 行 | 评审 9 次、22 条评论 | go test |
| 13 | S7 | hugo | #15590→#15637 | Go | 2 文件 / 193 行 | 只写症状 | go test |
| 14 | S8 | ripgrep | #3593→#3602 | Rust | 2 文件 / 147 行 | 两种触发路径；旧候选 B15 | cargo，很快 |
| 15 | S9 | jackson-core | #1849→#1850 | Java | 1 文件 / 110 行 | 只写症状 | Maven |
| 备选 | R1 | vue core | #15976→#15980 | TS | 2 文件 / 149 行 | 只写症状 | pnpm |

语言分布：Java 2（含 1 捆绑）、C 1（捆绑）、C++ 1（捆绑）、JS/TS 2（均捆绑）+ 备选 1、Rust 3（含 1 捆绑）、Python 4、Go 2。捆绑题 6 道，单题 9 道。

## 捆绑题核查结果

| 捆绑 | 基准提交（完整） | 各修复单独应用到基准 | 按合并顺序叠加（代码 / 代码+测试） | 基准到修复之间改过同一批文件的提交 |
|---|---|---|---|---|
| BB1 | `023f0a5e73b3eeec21131ce59fff47e9af1228ec`（3.x，2026-11-01） | 三个都干净 | 通过 / 通过 | #6407 的文件有 8 个中间提交，#6454 有 2 个，补丁仍干净应用 |
| BB2 | `e8ddf8d0bcee510e4cbbf6a06b383e6527972b66`（unstable，2026-10-19） | 三个都干净 | 通过 / 通过 | 只有 #5492（sentinel.c）有 6 个中间提交，补丁仍干净应用 |
| BB3 | `2060a762d3cfcc8f436ea464643e2246514c0fd9`（main，2026-10-29） | 代码三个都干净；#18490 的测试里 regenerator 的 real-world/output.mjs 不干净 | 通过 / 去掉该 output.mjs 后通过 | #18490 有 7 个（版本发布和其他 helper，多数改的是共用的 helpers-generated.ts），补丁仍干净应用 |
| BB4 | `1ec20f7a5978f553ca94a4ef3a3b65c4daa8ad0d`（main，2026-11-30） | 两个都干净 | 通过 / 通过 | #29620 的文件有 9 个中间提交，补丁仍干净应用 |
| BB5 | `6be8a51a08d34efdd15d3222de3de050c35ac95f`（master，2026-11-08） | 两个都干净 | 通过 / 通过 | 0 |
| BB6 | `9532701801cf2aada8b1450170c691192ff92bc7`（main，2026-10-28） | 两个都干净 | 通过 / 通过 | #11771 有 5 个（性能优化和许可证头），补丁仍干净应用 |

每个捆绑里的 issue 都早于或等于基准日期新开，或者说明里写明是老问题；没有哪个 bug 是同捆绑里另一个修复引入的（逐个读过 issue 和 PR 说明）。几个修复互相独立，各有各的测试文件。"bug 在基准上确实能复现"目前只做到静态确认（修复补丁能干净落在基准上、issue 描述的版本早于基准），运行层面要在 task-check 里对每个子问题分别确认"修复前失败"。

## 逐题说明

### BB1 jackson-databind 捆绑（Java）

- **#6357 → [PR #6362](https://github.com/FasterXML/jackson-databind/pull/6362)**：issue 2026-10-31 由 cowtowncoder 开，OKAN-SOFTWARE 修，11-01 合并。3 文件 72 行（BeanDeserializer、BeanDeserializerBase、BuilderBasedDeserializer）。症状：对象里出现既不是属性名也不是 `}` 的记号时，反序列化静默返回半成品，解析器停在对象中间。测试：新增 `UnexpectedToken6357Test.java`（218 行），另改 `BeanDeserializerVanillaTest.java` 1 行。
- **#6397 → [PR #6407](https://github.com/FasterXML/jackson-databind/pull/6407)**：issue 11-03 cowtowncoder 开，wozhenbang2004 修，11-10 合并，12 条评论、9 个提交。4 文件 63 行。症状：数组形式的不可变 builder 配 `@JsonCreator` 时，排在最后一个 creator 属性之前的普通属性被静默丢掉（issue 有完整复现）。测试：新增 `ImmutableBuilderWithCreator6397Test.java`。
- **#6299 → [PR #6454](https://github.com/FasterXML/jackson-databind/pull/6454)**：issue 10-18 Marti2203 开，cowtowncoder 修，11-16 合并。9 文件 75 行。症状：同时开 `APPLY_JSON_INCLUDE_FOR_CONTAINERS` 和 `WRITE_SINGLE_ELEM_ARRAYS_UNWRAPPED` 时，唯一元素被过滤掉的单元素容器只写出属性名，产生非法 JSON。测试：新增 `JsonIncludeUnwrapSingle6299Test.java`。
- **题面**：三个 issue 原文。#6357 的 issue 里有两段点名了 `_deserializeUsingPropertyBased` 的循环条件和 vanilla 循环，**要删掉**，只留症状和复现。另外两个只写症状，不用删。
- **新名字检查**：三个 PR 的测试都没用到修复新增的名字（#6407 测试里命中的 `build` 是测试自己定义的 builder 方法）。
- **构建**：JDK 17+，Maven。3.x 分支依赖 `jackson-core` 和 `jackson-annotations` 的 3.x SNAPSHOT，快照仓库里的版本早已前移，**镜像里要从同日期的 jackson-core 提交源码构建并 `mvn install`**，否则编译不过或行为不一致。全量测试约 7800 个（#6407 的 PR 说明里记的是 7775 个通过）；隐藏测试只跑三个新测试类加回归套件。
- **风险**：维护者 2026 年大量用 AI 找 bug，这几个 issue 写得很工整，可能是 AI 辅助写的。同一时期 bean 反序列化代码改动非常密集，task-check 必须逐个确认三个测试在基准上都失败。

### BB2 valkey 捆绑（C）

- **#4825 → [PR #4875](https://github.com/valkey-io/valkey/pull/4875)**：issue 10-03 madolson 开，quanyeyang 修，10-19 合并，评审 11 次。3 文件 200 行。症状：有序集合分数不再接受 `0x10` 这类十六进制（9.0 接受），导致 9.0 到 9.1 滚动升级时复制中断。测试：`tests/unit/type/zset.tcl` 加 9 行。
- **#4950 → [PR #4954](https://github.com/valkey-io/valkey/pull/4954)**：issue 10-19 rainsupreme 开，pirate329 修，10-27 合并。1 文件 108 行（ordered_index.c）。症状：btree 编码、分数不止一种的有序集合上，ZREMRANGEBYLEX 等按字典序范围的命令和 listpack 编码结果不同，主从永久不一致。测试：zset.tcl 加 100 行。
- **#5491 → [PR #5492](https://github.com/valkey-io/valkey/pull/5492)**：issue 11-18 xdk-amz 开，locker95 修，12-01 合并，评审 11 次含 2 次要求修改。3 文件 70 行。症状：Sentinel 接受 hello 消息里的负 epoch，回绕成 ULLONG_MAX 并持久化。测试：新增 `tests/sentinel/tests/21-hello-invalid-epoch.tcl`。
- **题面**：#4825 删掉"#3329 把解析器从 strtod 换成 ffc.h"这句原因说明；#4950 删掉"Regression from #4359"；#5491 删掉指向 sentinel.c 具体行的链接和 `strtoull()` 的点名，留症状和复现命令。
- **新名字检查**：三个都没有命中（新增的都是 C 内部函数，TCL 测试只用命令）。
- **构建**：`make -j6`，约 2 分钟，无外部依赖。测试 `./runtest --single unit/type/zset`，sentinel 测试用 `./runtest-sentinel`，都只在本机起进程，离线可用。
- **风险**：sentinel 测试会起多个实例，偏慢，偶有时序抖动，task-check 要跑两遍确认稳定。

### BB3 babel 捆绑（JS/TS）

- **#18369 → [PR #18371](https://github.com/babel/babel/pull/18371)**：issue 10-20 nicolo-ribaudo 开，joellemd 修，10-29 合并，评审 12 次。2 文件 148 行（block-scoping 插件 loop.ts）。症状：`for` 循环的条件和更新表达式里的闭包捕获的 `let` 变量被转译后全部共享一个绑定。
- **#18355 → [PR #18490](https://github.com/babel/babel/pull/18490)**：issue 10-19 zloirock 开，joellemd 修，11-13 合并，评审 14 次。6 文件 68 行（spread 插件 + 新 helper）。症状：`method(...argument())` 在 method 为 null 时，原生先执行 argument() 再抛 TypeError，babel 编译结果不执行 argument()。
- **#18512 → [PR #18527](https://github.com/babel/babel/pull/18527)**：issue 11-03 zloirock 开，joellemd 修，11-10 合并。6 文件 75 行（逻辑赋值和幂运算两个插件，package.json 新增的是 monorepo 内部包依赖，离线可用）。症状：`obj[++key]! ||= 1` 这类被 TS 包裹的成员目标被求值两次。
- **题面**：三个 issue 原文，都只写症状。#18355 和 #18512 的 issue 开头声明"用 LLM 辅助起草"，内容是人核对过的复现。
- **隐藏测试**：babel 的 fixture 分两种，`output.js` 要求输出逐字相同，`exec.js` 只检查运行结果。逐字输出对其他正确写法不公平，**只用 exec 类 fixture**：#18371 有 11 个 exec.js，#18490 有 2 个，#18527 有 2 个 exec.ts。#18371 的 `test/loop.skip-bundled.js` 导入了修复新增的 `moveCapturingTestAndUpdateIntoBody`，必须去掉；#18490 里重新生成的 regenerator `real-world/output.mjs` 也去掉。回归检查用这几个插件的原有 fixture（output.js 类在回归检查里会因输出变化而失败，需要改为只比较原来就通过的 exec 类，或接受 output 变化，搭建时定）。
- **构建**：Node 24 + yarn，镜像里先 `yarn install` 和 `make build`。测试用 jest 按包跑。
- **风险**：同期另有 #18684（11-23）修了 async generator 里的循环闭包，它依赖 #18371 的改动，所以没放进来。

### BB4 duckdb 捆绑（C++）

- **#29381 → [PR #29455](https://github.com/duckdb/duckdb/pull/29455)**：issue 11-25 exaroj 开，kevintruong 修，11-30 合并。5 文件 178 行。症状：2.x 里 `regexp_full_match`（以及 `~`）在字典压缩列上变慢，不再按字典执行。测试：新增 `regex_dictionary_execution.test`，用 `vector_type(...) = 'DICTIONARY_VECTOR'` 检查。
- **#29576 → [PR #29620](https://github.com/duckdb/duckdb/pull/29620)**：issue 11-30 Marti2203 开，kevintruong 修，12-03 合并。13 文件 413 行。症状：外连接空值一侧的表没有 rowid（VALUES、子查询、CTE）时，`COUNT(tbl.*)` 漏数真实的全 NULL 行，错误结果。测试：新增 `test_count_qualified_star.test`，另改两个 positional join 测试。
- **题面**：#29381 原文说明了原因（函数被标成可失败所以不能走字典执行），**删掉原因**，只留"2.x 变慢、不再按字典执行"，并补一句可检查的期望："常量且合法的正则在字典向量上应返回字典向量"。#29576 删掉"退回 `AnyColumnNotNull`（src/planner/binder/...）"这句位置说明。
- **隐藏测试**：sqllogictest 文件，只比结果，公平。#29620 改的两个 positional join 测试要先确认在基准上失败、且属于这个 bug，否则去掉。
- **构建**：CMake + Ninja，第三方库都在仓库里，离线可编。完整 release 编译 6 核约 20 到 30 分钟（接近上限），镜像里预编译并开 ccache，智能体改完增量编译 1 到 3 分钟。测试 `build/release/test/unittest "test/sql/..."`。
- **风险**：仓库大，镜像里建议浅克隆后导出基准提交。duckdb main 提交极密，同期其他候选（#29002、#29380、#29544）和中间提交冲突，没法和这两个放一起。#29455 本质是性能回归，测试检查的是内部向量类型，略偏实现细节，但 issue 标题本身就写了"no longer uses dictionary execution"。

### BB5 rollup 捆绑（TS）

- **#6642 → [PR #6645](https://github.com/rollup/rollup/pull/6645)**：issue 11-07 trackoor 开，mayankdhingra02 修，11-08 合并。3 文件 81 行。症状：对命名空间导入的属性 `delete ns.b` 被改写成 `delete id`，严格模式下语法错误。
- **#6650 → [PR #6651](https://github.com/rollup/rollup/pull/6651)**：issue 11-08 trackoor 开，rome-xi 修，11-12 合并，15 个提交、1 次要求修改。13 文件 485 行。症状：system 格式里对导出 `let` 的解构赋值生成非法代码，for-of/for-in 里的赋值没有同步导出。
- **题面**：两个 issue 的复现都放在 REPL 链接里（代码压缩编码在 URL 中），**要解码成代码贴进题面**，链接本身删掉（离线也打不开）。
- **隐藏测试**：用 `test/function/samples` 下的行为测试（#6645 约 8 组，#6651 有 6 组以上）；`test/form/samples` 的逐字输出比对只放进回归检查，不作为解题判据，理由同 babel。
- **构建**：npm ci；rollup 4 的解析器是 Rust 写的原生模块，镜像里需要装 Rust 工具链先编好原生部分（或确认 npm 上同版本预编译包可用），之后改 TS 不需要重编原生模块。测试 mocha，约 2 分钟。
- **风险**：#6645 的 PR 写明"generated with AI"（修复由 AI 生成，人工合并）。另外：原先想用的 #6541、#6562、#6565 三连在 PR 说明里写明后两个是 #6541 引入的回归，在 #6541 之前的基准上并不存在，已淘汰。

### BB6 arrow-rs 捆绑（Rust）

- **#11598 → [PR #11771](https://github.com/apache/arrow-rs/pull/11771)**：issue 10-15 mbutrovich 开，geoffreyclaude 修，11-30 合并，评审 13 次、27 条评论、11 个提交。arrow-row 2 个源文件，非测试约 467 行，内联测试约 708 行。症状：行格式对 Union 值的排序和 `lexsort` 不一致。
- **#11834 → [PR #11925](https://github.com/apache/arrow-rs/pull/11925)**：issue 10-22 mbutrovich 开，ninglinLiu 修，10-28 合并，评审 5 次。arrow-select 1 个源文件，非测试约 85 行，内联测试约 81 行。症状：`merge` / `merge_n` 合并字典时，合并后的值超出键类型范围会 panic。
- **题面**：两个 issue 都带了指向源码具体行的链接（lib.rs、list.rs、merge.rs、transform/mod.rs），**全部删掉**，留症状和复现。
- **隐藏测试**：测试是源文件里的 `#[cfg(test)] mod tests`，不是独立文件。grade.sh 要把参考版本的测试模块替换进智能体改过的源文件（或者搭建时把这两个测试模块挪成独立的集成测试文件），这一步比普通题麻烦，要先试通。PR 另改了 benches，不用。
- **构建**：cargo，`cargo test -p arrow-row -p arrow-select` 首次编译约 10 分钟，预编译后增量很快。
- **风险**：#11925 单看只有 85 行、1 个文件，偏简单；捆绑整体的难度主要来自 #11771。同期 #11144（parquet UTF-8 校验，评审 17 次）的测试和中间提交冲突，没放进来。

### S1 nushell #19051 → [PR #19052](https://github.com/nushell/nushell/pull/19052)（Rust）

- issue 2026-09-19 weirdan 开，fdncred 修，09-21 合并。基准 `394a9ec849e07f32d40f2f368573f59552c16e8f`。7 文件 722 行（内联测试 0）。测试：`crates/nu-command/tests/commands/try_.rs` 加 366 行。
- 症状：嵌套 `try` 里的 `finally` 不执行。issue 只写症状，没有位置。
- **题面要补**：修复同时修了 PR 说明表格里的另外几种情况（错误和 return 穿过 finally 的顺序、break/continue 穿过 finally），隐藏测试覆盖了这些，题面要把 PR 说明里的"之前 / 期望"表格一起给出，否则不公平。
- 新名字检查：测试没用到新名字。构建：cargo，nushell 全量编译 10 到 15 分钟。风险：维护者自己合并，无评审；难度依据是规模。

### S2 poetry #11262（+#11300）→ [PR #11301](https://github.com/python-poetry/poetry/pull/11301)（Python）

- #11262 2026-11-23 thomaschhh 开，notatallshaw 修，12-08 合并，radoering 评审通过。基准 `3cc663a738522c90dc2b50fcadc74e39ada4b73a`。2 文件 217 行（puzzle/provider.py、solver.py）。测试：`tests/puzzle/test_solver.py` 加 230 行。
- 难度：先有另一个方案 #11264（只修了 #11262），维护者采用了这个更彻底的。issue 只写症状（锁文件里同一个包两个版本的 marker 重叠），原文把起因归到 poetry-core 的一个提交，但修复在 poetry 自己的求解器里，这段可以保留（是真实的误导信息），也可以删，搭建时定。
- **注意**：同一 PR 还关了 #11300，那个 issue 是修复者本人写的。测试文件里两类用例混在一起：要么只保留 #11262 相关用例，要么把 #11300 的症状描述（"`sktime[dl,notebooks]` 锁定卡住"）也写进题面，它只描述症状，不暗示修法。
- 构建：纯 Python，测试用仓库内的假包源，离线。风险：#11262 的原始复现要联网锁 torch，题面要说明"测试里用的是模拟仓库"。

### S3 sympy #30976 → [PR #30986](https://github.com/sympy/sympy/pull/30986)（Python）

- issue 2026-11-06 vatsalyd 开，smichr 修，11-09 合并，oscarbenjamin 评审。基准 `81a4fafbf9c60c6ef434a495aaa34a03c65118fc`。3 文件 287 行。测试：`test_exprtools.py`、`test_solveset.py`。
- 症状：符号推断把会变号的有理式当成恒负，导致 `Abs`、`sqrt` 返回负值。issue 只写症状和复现。难度：之前有另一个修法 #30978 没被采用。
- 这是 #30882 引入的回归，所以只能当单题（基准就是修复的父提交，bug 存在）。新名字检查：命中的 `in`、`or` 是误报。构建：纯 Python，测试几秒。

### S4 astropy #20777 → [PR #20884](https://github.com/astropy/astropy/pull/20884)（Python）

- issue 2026-11-04 hayesla 开，astrofrog 修，11-19 合并，评审 7 次含 1 次要求修改。基准 `510e4aa407bc8db18f373e53b36914ac6172d3ce`（合并提交的第一父提交）。2 文件 258 行（新增 `_quantity_helpers.py` 212 行）。测试：`wcsaxes/tests/test_misc.py` 加 343 行。
- 症状：在 WCSAxes 上用 world 变换画 Quantity 时单位被静默丢掉。难度：替代了先前的方案 #20779。
- **题面要补**：修复对一批绘图方法都做了 Quantity 支持，测试覆盖面比 issue 宽。题面要列出哪些方法要支持 Quantity、单位不兼容时抛什么异常（从 PR 说明和 api 变更说明里取）。
- 构建：C 扩展约 5 分钟，需要 matplotlib；这些测试不是图像比对。新名字检查：命中的 `to_value` 等是已有 API。

### S5 celery #11088 → [PR #11101](https://github.com/celery/celery/pull/11101)（Python）

- issue 2026-11-12 ChristianMurphy 开，MokuLakshithReddy 修，11-23 合并，21 个提交，ChristianMurphy 两轮要求修改。基准 `a94212e38aac61d066e9679d93746aaaed583dc9`。1 文件 105 行（worker/consumer/consumer.py）。
- 症状：worker 收到没注册的任务名时，errback 不调用，所在 chain 和 chord 永远 PENDING。
- **题面要删**：issue 末尾"I'd pass the chord, the errbacks and the chain..."（等于给出修法）和折叠的"Cause"一节（点名 `Consumer.on_unknown_task()`）。
- **隐藏测试**：只用 `t/unit/worker/test_consumer.py` 的新增用例（241 行）；`t/integration`、`t/smoke` 要消息队列和容器，不用。
- 新名字检查：无。构建：纯 Python。风险：难度主要来自评审轮数，代码量不大。

### S6 etcd #22633 → [PR #22634](https://github.com/etcd-io/etcd/pull/22634)（Go）

- issue 2026-10-20 slucheninov 开，NUAAwqy 修，11-11 合并，评审 9 次、22 条评论。基准 `647766500ad7ddf9359461c70241e88aa1056bd6`。3 文件 141 行（另新增内部包 `server/internal/legacyv2`）。测试：`server/etcdserver/apply/apply_test.go` 加 96 行。
- 症状：3.5→3.6→3.7 升级后启动时重放旧版 v2 WAL 记录直接 panic。issue 带 panic 堆栈（会指向 apply.go，这是自然的症状信息，保留）。
- **隐藏测试要裁**：`TestRequestV2RejectsMalformedInput` 直接调用修复新建的 `legacyv2.Request`，去掉；其余三个测试通过 apply 的行为检查，保留。
- 构建：Go，镜像里 `go mod download`。风险：测试要构造旧版 v2 请求的字节，依赖测试文件自己的辅助函数，不依赖修复代码。

### S7 hugo #15590 → [PR #15637](https://github.com/gohugoio/hugo/pull/15637)（Go）

- issue 2026-11-14 willfaught 开，bep 修，11-25 合并。基准 `7f0b4416ba85844078be57903eec62f61b5ddeb5`。2 文件 193 行（tpl/tplimpl）。测试：`templatestore_integration_test.go`、`hugolib/rebuild_test.go`（txtar 集成测试）。
- 症状：`baseof.xml` 能作为自定义 XML 格式（Atom）的基础模板，却不作用于 RSS。只写症状。
- 新名字检查：无。构建：Go，`go test ./tpl/tplimpl/ ./hugolib/ -run ...`，hugolib 测试较慢。

### S8 ripgrep #3593 → [PR #3602](https://github.com/BurntSushi/ripgrep/pull/3602)（Rust，旧候选 B15）

- issue 2026-11-05 codedeviate 开，tanveer-arch 修，11-20 合并。基准 `16f9b2e64a42c43a469f72260226a6c65a4c88b9`。2 文件 147 行（searcher core.rs、glue.rs）。测试：`tests/regression.rs` 加 18 行。
- 症状：`-v -m N -A k` 在两种情况下把后面所有行都当匹配输出。
- **题面要删**：issue 里分析原因的段落点名了 `has_exceeded_match_limit()` 和 `src/searcher/core.rs`，删掉，留两种触发条件和复现。
- 构建：cargo，几分钟。风险：无评审，测试只有 18 行，但要覆盖慢路径和跨缓冲区两种情况。

### S9 jackson-core #1849 → [PR #1850](https://github.com/FasterXML/jackson-core/pull/1850)（Java）

- issue 2026-11-30 yppp 开，akasakariko 修，12-03 合并。基准 `67c8f2942eee09a12a08f91f2cdb9c5948131539`（3.x）。1 文件 110 行。测试：新增 `AsyncKeywordTerminator1849Test.java`，`AsyncNaNHandlingTest.java` 加 24 行。
- 症状：非阻塞解析器遇到 `true[1]`、`null{}` 这类紧跟 `[`/`{` 的关键字时报错，阻塞解析器正常。只写症状。
- 构建：Maven，约 2 分钟。风险：难度一般（单文件）。也可以和同仓库的 #1817→#1821（3 文件 44 行，issue 点名了位置，要删）组成两题捆绑，已核对两者在基准 `9b1561f7d1eae3c85cce0f39d1b2903e0d510323` 上叠加干净。

### R1 备选：vue core #15976 → [PR #15980](https://github.com/vuejs/core/pull/15980)（TS）

- issue 2026-10-22 YuWuChen82 开，edison1105 修，11-03 合并。基准 `46e5dbf0f9cd2a4939732bca9dbcda31bf1fb9a3`。2 文件 149 行。症状：KeepAlive + Suspense 下异步后代在非激活时完成，切回来后陷入无限微任务重试。
- 放备选的原因：测试 570 行，覆盖了 PR 顺带修的 hydration 等其他情况，要么裁测试，要么在题面补行为说明；无评审。

## 旧候选里形式上合格的

candidates.md 里的 B2（pydantic，4 个代码文件）、B4（astropy #21038，4 文件 105 行）、B9（prettier，3 文件）、B10（prettier #20204，6 文件 113 行）、B15（已收为 S8）按文件数都过线。但试点的 B16 也是 4 个文件、一行根因，几分钟就做完，**文件数这个指标单独用不可靠**，所以这次以行数、评审轮数、"issue 只写症状"为主。B4 的测试比 issue 宽（PR 说明自己写了"顺带修了更多问题"），B2 纯 Python 修法过不了期望 `SchemaError` 的测试，这两个不推荐。B10 可作为备选。

## 淘汰记录（同样是实测结论，供以后复查）

- **测试依赖修复新起的名字**：jackson-databind #6224（`_useVanillaProcessing`）、celery #10901（`_cancel_connection_timer_entries`）、#10975（`_retry_publish`）、#11135（`try_claim_chord_unlock` 等）、#11176（`_get_key_for_chord_done`）、astropy #20544（`simplify_basic_index`）、hugo #15325（`CompareNumbers`）、#15364（`NewSkipBOMReader`）。
- **捆绑里后一个 bug 由前一个修复引入**：rollup #6541 + #6562 + #6565（后两个 PR 说明写明是 #6541 的回归）；sympy #30540 + #30986（#30986 修的是之后 #30882 引入的回归）。
- **补丁和中间提交冲突，同一基准放不下**：duckdb #29380、#29544；arrow-rs #11144；jackson-core #1834；babel #18684（依赖 #18371）。
- **issue 直接点名位置或给出修法，且删掉后信息不够**：jackson-databind #6439（issue 写明缺了哪个方法的覆盖）。
- **混合了性能改动、issue 晚于 PR**：caddy #8025。
- **需要外部服务**：diesel #5384（PostgreSQL）；nats-server 的 JetStream 题测试慢且容易抖，未选。
- **issue 是机器人开的**：biome #12232、#12206（coderabbitai）。

## 这条赛道难在哪

1. **"测试不依赖新名字"淘汰率很高**：2026 年的修复 PR 普遍顺手抽 helper 并直接给 helper 写单元测试，按这条规则大约三分之一的好题被刷掉。
2. **活跃仓库很难凑同一基准**：duckdb、rollup、jackson 这类仓库同一模块几天内就有多个修复，补丁要么冲突，要么后一个 bug 是前一个修复造成的。能凑成的捆绑多是"不同子模块、时间相近"的组合。
3. **逐字输出类测试**（babel、rollup 的 output/form fixture、biome/ruff 的快照）对其他正确写法不公平，只能用行为测试判对，可用的隐藏测试因此变少。
4. **Rust 内联测试**（arrow-rs）要在 grade.sh 里把测试模块替换回去，搭建成本高。
5. **大量 issue 和修复由 AI 辅助完成**（issue 里自己声明的有 babel 两个、jackson 一个，"generated with AI" 的 PR 有 rollup #6645），无法证明是纯人写；项目本身是人写的。
