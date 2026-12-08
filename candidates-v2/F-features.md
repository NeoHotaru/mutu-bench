# F 赛道（功能实现）候选

2026-12-08 检索。窗口：功能 PR 在 2026-09-08 至 2026-12-08 之间合并。全部为实测数据（GitHub API），**没有构建镜像，也没有跑任何测试**。

## 怎么筛的

1. 和 B 赛道共用一次扫描（240 个仓库，64,446 个已合并 PR）。机器初筛：标题或标签像功能（add、support、feat、implement、option 等）；非测试代码 200 到 1600 行；带测试；**没有改动依赖清单**（package.json、Cargo.toml、go.mod、pyproject.toml、pom.xml、build.gradle 等一律排除）。人工复筛的 206 个仓库剩 981 个，其中 biome 一家占 354 个（大多是新 lint 规则），基本没看。最后补扫完的 34 个仓库（polars、oxc、gitea、astro、datafusion、webpack、cpython 等）又出 596 个，**没有人工复筛**。
2. 人工复筛：功能能否只凭 PR 描述和关联 issue 实现出来；隐藏测试调用的公开 API（函数名、参数、CLI 参数、配置键）是否在描述里写明；测试是否离线可跑。
3. **污染检查**：模型知识截止 2026 年 6 月。PR 创建早于 2026 年 7 月的一律不要（PR 里的代码在截止前就公开了），例如 nlohmann/json #4965（2025-10 开的 PR）、valkey #4019（06-23）、#3253（02-24）、sympy #29422（03-15）都因此淘汰。另查了"同一功能有没有截止前的失败 PR"，结果写在各题风险里。
4. 用脚本提取"测试里用到、修复新增的名字"，逐个对照 PR 描述，没写明的列为"题面要补"或"测试要裁"。

说明：构建时间是经验估计，**没有实测**；其余数字都是实测。行数是非测试代码的增加加删除行数，生成代码和附带工具单独标出。PR 创建日期列出来是为了核对污染。

## 排名总表

| 排名 | id | 仓库 / PR | 语言 | 创建 → 合并 | 非测试代码 | 测试 | 评审 | 题面是否够用 | 构建 |
|---|---|---|---|---|---|---|---|---|---|
| 1 | F1 | [redis #15986](https://github.com/redis/redis/pull/15986) BITRANGEINTARRAY 命令 | C | 10-15 → 10-28 | 7 文件 / 759 行，其中压测脚本 351 行、生成的 commands.def 36 行，核心约 370 行 | bitroar.tcl +661 | 53 次（sundb 25 次） | 够：语法、语义、示例都在描述里 | make，快 |
| 2 | F2 | [ripgrep #3462](https://github.com/BurntSushi/ripgrep/pull/3462) `--in` / `--in0` | Rust | 07-05 → 11-22 | 6 文件，非测试约 254 行（另有约 198 行内联测试） | tests/input.rs 等 3 个 | 5 次，1 次要求修改，18 条行内评论 | 够，补两点 | cargo，快 |
| 3 | F3 | [pandas #66785](https://github.com/pandas-dev/pandas/pull/66785) `DataFrame.select` | Python | 08-15 → 09-10 | 3 文件 / 320 行 | test_select.py 495 行 | 29 次，1 次要求修改 | 够，补错误消息 | C 扩展，较慢 |
| 4 | F4 | [matplotlib #32437](https://github.com/matplotlib/matplotlib/pull/32437) `subplot_mosaic` 的 sharex/sharey 字符串 | Python | 10-04 → 11-13 | 4 文件 / 279 行 | test_figure.py +92 | 17 次，29 条行内评论 | 够，补错误消息 | C 扩展，中等 |
| 5 | F5 | [simdjson #2881](https://github.com/simdjson/simdjson/pull/2881) 窄整数和 float32/64 取值方法 | C++ | 09-24 → 09-25 | 6 文件 / 524 行（头文件库） | 2 个测试文件 +347 | 0（作者自己合并） | 够：方法名和错误码都写了 | CMake，中等 |
| 6 | F6 | [fastapi #16573](https://github.com/fastapi/fastapi/pull/16573) 组合多个 query/header/cookie 参数模型 | Python | 10-21 → 10-21 | 6 文件 / 355 行，其中 docs_src 示例 46 行 | 2 个测试文件 +455 | 0 | 基本够，要裁测试 | 纯 Python |
| 7 | F7 | [redux-toolkit #5604](https://github.com/reduxjs/redux-toolkit/pull/5604) `pollingInterval` 可为函数 | TS | 11-08 → 11-08 | 7 文件 / 291 行 | 4 个测试文件 +441 | 2 次，8 条行内评论 | 够 | yarn + vitest |
| 8 | F8 | [nushell #19328](https://github.com/nushell/nushell/pull/19328) `to csv/tsv --quote --escape` | Rust | 10-23 → 11-20 | 3 文件 / 307 行 | csv.rs、tsv.rs +140 | 14 次，24 条行内评论 | 够 | cargo，较慢 |
| 9 | F9 | [gson #3162](https://github.com/google/gson/pull/3162) 内置 `java.util.Optional*` 适配器 | Java | 11-03 → 11-04 | 3 文件 / 220 行 | JdkOptionalTest.java 292 行 | 6 次，24 条行内评论 | 够，补一处 | Maven，快 |
| 10 | F10 | [k6 #6360](https://github.com/grafana/k6/pull/6360) `--scenario` | Go | 08-31 → 09-11 | 4 文件 / 214 行 | 4 个测试文件 +287 | 3 次，1 次要求修改 | 够，要裁测试 | go，中等 |
| 11 | F11 | [vitest #11558](https://github.com/vitest-dev/vitest/pull/11558) `--last-failed` | TS | 10-12 → 10-19 | 14 文件 / 216 行 | 2 个 e2e 测试 +349 | 1 次 | 描述偏短，要补 | pnpm，中等 |
| 12 | F12 | [fiber #4800](https://github.com/gofiber/fiber/pull/4800) 重定向时额外丢弃的敏感头 | Go | 10-25 → 10-26 | 9 文件 / 242 行 | 8 个测试文件 +1055 | 6 次，19 个提交 | 够，要裁测试 | go，快 |
| 备选 | F13 | [guava #8846](https://github.com/google/guava/pull/8846) 带范围的 indexOf/lastIndexOf | Java | 11-09 → 11-09 | 16 文件 / 552 行 | 16 个测试文件 +778 | 0（内部同步） | 够：标题就是 API | Maven，较慢 |
| 备选 | F14 | [valkey #4679](https://github.com/valkey-io/valkey/pull/4679) INCREX 的 LBOUND/UBOUND/SATURATE/ENX/PERSIST | C | 09-15 → 10-18 | 6 文件 / 304 行 | 3 个测试文件 +453 | 30 次 | 够 | make，快 |
| 备选 | F15 | [duckdb #28018](https://github.com/duckdb/duckdb/pull/28018) 简单 CASE 的 WHEN 支持比较运算符 | C++ | 10-28 → 11-02 | 10 文件 / 297 行，但约 175 行是生成代码，手写约 120 行 | case_when_comparison.test 190 行 | 0 | 够 | 编译 20 到 30 分钟 |
| 备选 | F16 | [hugo #15423](https://github.com/gohugoio/hugo/pull/15423) Language 的 Translate 和 Format* 方法 | Go | 10-07 → 10-11 | 6 文件 / 206 行 | 2 个测试文件 +54 | 0 | 要补全方法名 | go |

语言分布（正选 12 道）：Python 3、TS 2、Rust 2、Go 2、Java 1、C 1、C++ 1。备选再补 Java、C、C++、Go 各一。

## 逐题说明

每题的"题面"默认是 PR 描述加关联 issue；"要补"是隐藏测试用到、但描述里没写的事实。

### F1 redis #15986 BITRANGEINTARRAY（C）

- 作者 aviggiano，sundb 评审 25 次后通过，oranagra 参与。44 个提交。基准 `c01d00bed720caf6796a6d25ca9e2b4208295055`（unstable）。
- 改动：bitops.c +183/-5、bitroar.c +87、bitroar.h +7、server.h +1、新命令定义 `src/commands/bitrangeintarray.json` +89、生成的 `commands.def` +36，另有压测脚本 `tools/bitroar-intarray-bench.py` 351 行（参考补丁里应去掉）。
- 题面：描述给了完整语法 `BITRANGEINTARRAY key start end [BYTE|BIT] [LIMIT count] [ZEROS]`、偏移编号规则、范围语义（同 BITCOUNT）、多个示例和对原生位图的行为。测试里的错误都是 redis 通用错误（参数个数、非整数、syntax error），无需额外说明。
- 要补：commands.def 由 `utils/generate-command-code.py` 从 JSON 生成，题面提示一句即可（离线可运行）。
- 构建测试：`make`，`./runtest --single unit/bitroar`。离线。
- 风险：redis 8.x 的 roaring 位图（bitroar）是较新的内部结构，难度主要在这里。

### F2 ripgrep #3462 `--in` / `--in0`（Rust）

- 作者 ltrzesniewski，BurntSushi 和 okdana 评审，1 次要求修改。基准 `5302ffaeb2d8b582603f5c88bf352d4c631cf684`。关联 issue #3459（作者本人，07-01）和 #273（2016 年的老需求）。
- 改动：flags 定义和参数处理等 6 个文件；源文件里另有约 198 行内联测试（参数解析单测），算测试。
- 题面：描述写明了两个参数、`-` 表示标准输入、`--in` 支持 LF 和 CRLF、`--in0` 用 NUL 分隔、可重复使用、等价于把路径写在命令行上。
- 要补：描述里有两处划掉的旧设计（"相对路径相对输入文件解析"和"忽略空行"），题面要明确最终行为（按当前目录解析；空行怎么处理以测试为准，搭建时核对）。
- 测试：新增 tests/input.rs，tests/util.rs 的辅助函数改动要一起放进隐藏测试。
- 风险：PR 创建于 07-05，晚于截止；搜了 2026 年 6 月前的 PR，没有找到同功能的实现。

### F3 pandas #66785 `DataFrame.select`（Python）

- 作者 rhshadrach，评审 29 次（jbrockmendel、jorisvandenbossche、Dr-Irv 等），1 次要求修改。基准 `a6961ff6d0ac3ed6a1b12d99cb726256a0f26b93`。关联 issue #61522。
- 改动：frame.py +164、新文件 core/methods/select.py 155 行、col.py 1 行。
- 题面：issue 给了 API 草案，PR 描述列了全部关键决策（总是返回 DataFrame、位置参数是列名或表达式、关键字参数按 assign 语义计算新列、按顺序求值、MultiIndex 规则、哪些混用会报错）。
- 要补：测试用 `pytest.raises(TypeError, match=msg)` 检查若干错误消息原文，题面要给出这些消息，或者 grade 时放宽为只检查异常类型。
- 构建：meson + Cython，镜像里预编译。测试 `pytest pandas/tests/frame/methods/test_select.py`。
- **风险**：截止前有过两个同名 PR，[#61527](https://github.com/pandas-dev/pandas/pull/61527)（2025-05，已关闭）和 [#53609](https://github.com/pandas-dev/pandas/pull/53609)（2023，已关闭），模型可能见过类似实现。API 细节和这次合并的版本不同，但仍有一定泄题风险，报告里要注明。

### F4 matplotlib #32437 `subplot_mosaic` 的 sharex/sharey 字符串（Python）

- 作者 nillohitroy，ksunden 和 timhoffm 评审 17 次，29 条行内评论，23 条评论，历时 6 周。基准 `dff0b1042eb869777fe16b6c9ea2a8617ae8964b`。
- 题面：描述写明支持 `'all'`、`'row'`、`'col'` 和 True/False；按 GridSpec 和行列跨度分组，跨度完全相同才共享；还给了跨行轴的例子和刻度标签处理。
- 要补：测试检查两类 ValueError（非法字符串、传字典）的消息原文，要给出或放宽。
- 构建：镜像构建时会下载 freetype 和 qhull（构建期允许联网）。测试不是图像比对。
- 风险：需求来自 2020 年的 issue #18305，社区早有讨论，但没找到截止前的实现 PR。

### F5 simdjson #2881 窄整数和 float32/float64 取值方法（C++）

- 作者 lemire（维护者），次日自己合并，无评审。基准 `b04be0e7337e6223e2efb4a1af593ffb4419c93e`。
- 改动：value.h/-inl.h、document.h/-inl.h、std_deserialize.h、compiler_check.h，共 524 行，都是头文件。
- 题面：描述写明新增 `get_uint8()`、`get_int8()`、`get_uint16()`、`get_int16()`，出现在 value、document、document_reference 及其 simdjson_result 包装上，`get<T>()` 和 `get(T&)` 同样支持；超范围返回 `NUMBER_OUT_OF_RANGE`；还有 `std::float32_t` / `std::float64_t`。测试用到的新名字全部在描述里。
- 构建：CMake 编测试，`std::float32_t` 需要 GCC 13 以上（镜像的 Debian bookworm 自带 GCC 12，**要另装新版编译器**）。PR 新增了 compiler_check.h 做特性检测，旧编译器下 float 部分的测试可能被条件编译跳过，搭建时要核对确实跑到了。
- 风险：改动模式重复（几个类型、几个类各写一遍），代码量大但思路简单；无评审。

### F6 fastapi #16573 组合多个 query/header/cookie 参数模型（Python）

- 作者 tiangolo，当天合并。基准 `e865cc74fb98376f7e024bda6a9c0a82fff30614`。描述注明"用 Codex 辅助、人工审过"。
- 改动：dependencies/utils.py +142/-74、openapi/utils.py +40/-50、routing.py、models.py，另有两个 docs_src 示例文件 46 行。
- 题面：描述说明了要支持的情形（多个模型组合、与依赖组合时 `extra="forbid"`、同名参数各自默认值和校验、不同的 header 转换设置）。关联的老 issue #12481、#12944 可以一起给。
- 要裁：测试里有用例调用内部函数 `_get_request_param_names`，去掉；`test_tutorial003.py` 依赖参考补丁新增的 docs_src 文件，要么去掉，要么把示例文件当作题目输入提供。
- 要补：测试会比对生成的 OpenAPI 文档，组合模型在 OpenAPI 里怎么展开要在题面说明。
- 构建：纯 Python，测试快。

### F7 redux-toolkit #5604 `pollingInterval` 可为函数（TS）

- 作者 markerikson（维护者），2 次评审。基准 `d09838254551757aadbe37e61742e938054592e6`。关联 issue #2639（2022）。
- 题面：描述写明函数接收当前缓存条目、返回毫秒数；适用于哪些 hook 和 `initiate()` / `updateSubscriptionOptions`；何时调用（请求结束后排下一次时，pending 时不调用）；多个订阅者取最小值。测试导入的新类型 `PollingInterval` 在描述里有。
- 要裁：`runtimeRecord.fuzz.test.ts` 的改动只是适配，不作为解题判据；`polling.test-d.tsx` 是类型测试，要用 `vitest --typecheck` 跑，可保留也可去掉，搭建时定。
- 构建：yarn workspace，vitest。

### F8 nushell #19328 `to csv/tsv --quote --escape`（Rust）

- 作者 stackedbyaradhya，fdncred 评审 14 次、24 条行内评论。基准 `624b8edddff7658f16dec987f790bef3d671656a`。
- 题面：描述写明给 `to csv`、`to tsv` 加 `--quote`/`-q` 和 `--escape`/`-e`，和 `from csv` 对称，还点出了 csv 库里 `escape` 只在关掉 `double_quote` 后才生效这个坑。
- 测试：csv.rs、tsv.rs 里的端到端用例（含"写出再读回"的往返测试）。脚本提示测试里出现 `escape_delimited_field`，搭建时要核对它是测试内部的辅助函数还是修复新增的名字。
- 构建：cargo，nushell 全量编译较慢，预编译后增量还行。

### F9 gson #3162 内置 `Optional*` 适配器（Java）

- 作者 cushon，Marcono1234 和 eamonnmcmanus 评审 6 次、24 条行内评论。基准 `57731049da3e415be3d5d34db1ca3b80f3c73810`。
- 题面：描述写明为 `Optional`、`OptionalInt`、`OptionalLong`、`OptionalDouble` 提供内置适配器，并且**保持原来反射方式产生的 JSON 形状**（`{"value":...}` / `{}`，以及 `{"isPresent":...,"value":...}`），类名 `JdkOptionalTypeAdapters` 也在描述里。
- 要补：有一处断言检查 `gson.getAdapter(...).toString()` 包含 `JdkOptionalTypeAdapters`，题面要说明适配器的 toString 要带这个类名，或者删掉这条断言。
- 构建：Maven，几分钟。
- 风险：代码量偏小（220 行），但要兼容旧 JSON 形状，细节多。

### F10 k6 #6360 `--scenario`（Go）

- 作者 inancgumus，szkiba 要求修改 1 次后通过。基准 `94ad439c80770aa9dfeb128ff3b052c7ded1196e`。关联 issue #2780（2022）、#5792（作者本人，2026-04）。
- 题面：描述有完整示例脚本和命令行用法。
- 要裁：`internal/cmd/scenarios_test.go`（112 行）直接测内部函数 `selectScenarios`、`dropScenarioThresholds`、`readConfigLayers`，描述没提，去掉；保留 `internal/cmd/tests/cmd_scenarios_test.go`（151 行，走命令行）和 once、config 两处小改动。
- 要补：被丢弃场景的阈值怎么处理、和 `--once` 的配合，测试里有检查，题面要写清楚（描述里有部分说明）。
- 构建：Go，`go mod download` 后离线。

### F11 vitest #11558 `--last-failed`（TS）

- 作者 sheremet-va（维护者），1 次评审。基准 `707f8adf4bdaffd508e3023e8b44ba1ceafa737f`。
- 题面：描述只有几行：只跑上次失败的测试；`results.json` 按文件记录失败测试的全名（`failedTests`）；测试以外的失败（钩子、收集）整文件重跑；新增 `TestSpecification.testNames` 过滤；可和 `vitest list` 等配合；watch 模式只影响第一次运行。
- 要补：e2e 测试会读写缓存目录里的 results.json，字段结构要在题面给全。
- 构建：pnpm monorepo，预构建；e2e 测试在临时目录里跑 vitest 子进程，离线可用。
- 风险：14 个文件的分散改动，题面短，可能偏难也可能不公平，筛题时重点看。

### F12 fiber #4800 重定向时额外丢弃的敏感头（Go）

- 作者 gaby（维护者），6 次评审，19 个提交。基准 `ede8ca090fa4d83a1a055b8d1cfe4ad640694f94`。
- 题面：描述很长（约 6000 个字符），写明新增 `RedirectSensitiveHeaders`（加在 `proxy.SecurityPolicy`、`client.Client`、`client.Request`、`client.Config`）和 `SetRedirectSensitiveHeaders`，默认不生效；顺带两处修正（不分大小写删除内置敏感头、重试时从原请求重新开始重定向链）也写了。
- 要裁：`internal/crosshost` 的单测用到 `Join`、`List`、`redirectOptionsFor` 等内部函数，描述没写，去掉；保留 proxy 和 client 的行为测试。
- 构建：Go，测试只起本机服务。

### 备选

- **F13 guava #8846**：基准 `63200334bc545365d0ac675dda5667ce4673ad0b`。8 个原始类型工具类各加两组重载，标题就是完整 API。同步自 Google 内部，没有评审。模式高度重复，量大但不难，所以放备选。构建要编 guava 和 android 两套，偏慢。
- **F14 valkey #4679**：基准 `e1b4ec84554a0eedb865487a0cc0be3443cfbc63`。在 INCREX（#3253，09-15 合并，已在基准里）上加 LBOUND、UBOUND、SATURATE、ENX、PERSIST，描述写清了每个选项的回复格式，评审 30 次。和 F1 同属 C，C 已有一道，放备选。
- **F15 duckdb #28018**：基准 `ca0add188f821c55e2829f5a66a4592484d08203`。语法写在描述里，测试是 sqllogictest。但它改的是新的 PEG 语法，297 行里约 175 行是脚本生成的（`transform_generated_trampoline.cpp`、`inlined_grammar.hpp`、规则编号文件），手写约 120 行，没达到 200 行门槛；智能体要知道去跑生成脚本。编译时间长。
- **F16 hugo #15423**：基准 `5379c10923388e3be680f2e6a42ec2fb2c91592a`。描述只举了 `Translate` 的例子，`Format*` 具体有哪些方法要从测试里补全；提交带 "Co-Authored-By: Claude Opus 5.5"，修复本身由 AI 参与。

## 淘汰记录

- **PR 在截止前就公开**：nlohmann/json #4965（2025-10）、#5272（07-11 开，但描述写明之前有 3 个失败 PR #5142、#5099、#4994，且一半行数是 single_include 的生成副本）、valkey #4019、#3253、#866、sympy #29422、statsmodels #10623（cherry-pick 了 2015 到 2021 年的旧提交）。
- **大部分行数是生成代码**：prometheus #19827（1461 行里 1414 行是 goyacc 生成的解析器）。
- **测试文件被算成代码、真实代码太少**：caddy #8201（6 个 `.caddyfiletest` 是测试，真实代码只有约 37 行）。
- **描述不足以推出 API**：scrapy #8207（描述只有一个链接）、prometheus #20235（全新包，API 全靠测试）、jj #10079（`fill` 新参数签名描述不清，测试只有 35 行）。
- **实为 bug 修复**：mockito #3853（2019 年的 bug），测试还用了内部类。
- **base 分支不是主线**：TanStack/query #12679（合进 `query-v6` 分支），可作备选。

## 这条赛道难在哪

1. **"API 必须写在描述里"很难满足**：多数功能 PR 的描述只写动机，测试却直接调用新类、新函数、新配置键，要么补很多 API 说明（越补越像把答案告诉模型），要么裁掉大半测试。上面每题都列了要补和要裁的内容。
2. **污染**：很多功能对应的是多年前的老 issue，截止前常有失败的 PR（pandas、nlohmann 都查到了），只能尽量选 PR 本身创建于 7 月以后的，并在报告里标注。
3. **生成代码和附带文件让行数虚高**：解析器生成文件、single-header 合并副本、文档示例、压测脚本、被误算成代码的测试文件，都要人工剔除后再看是否过 200 行。
4. **维护者自写自合的功能 PR 很多**（tiangolo、markerikson、sheremet-va、lemire），没有评审轮数可参考，难度只能看规模。
