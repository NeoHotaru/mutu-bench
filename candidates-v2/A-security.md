# A 赛道（安全修复）难题候选 v2

2026-12-08 检索。只做了检索和测量，**没有构建镜像，也没有试做**。每道题建题时仍要按 `tasks/README.md` 跑 task-check（修复前隐藏测试失败、修复后通过两次）。

## 1. 检索方法和统计口径

- **公告来源**：用 GitHub 公告接口拉下发布日期在 2026-09-08 至 2026-12-08 的全部已审核公告（2785 条，npm、pip、Go、Rust、Maven、Composer、RubyGems 等），再对 c-ares、php-src、h2o、vim、mosquitto 等 C/C++ 仓库单独查仓库公告（C/C++ 项目不在 GitHub 公告库的生态包里）。
- **修复规模**：对公告引用的每个修复提交或 PR，用 GitHub API 取逐文件增删行数。下文"非测试代码"排除了：测试目录和测试文件（tests/、spec/、testdata、`*_test.go`、`*.phpt`、`*Test.java`、`*_spec.rb` 等）、文档和 changelog、lock 文件、版本号文件、package.json/Cargo.toml/pom.xml 等清单、`dist/` 构建产物。少数被脚本计入的配置文件（如 coraza.conf-recommended、osv-scanner.toml、release-notes）已在逐题说明里人工扣除。行数 = 增加 + 删除。**Rust 源文件里的内联测试模块（`#[cfg(test)]`）没法按文件名区分，计入了代码**，涉及的题目已注明。
- **基准提交**：跨多个提交的捆绑题，用 GitHub compare 核对了这些提交在不在同一条提交链上、中间隔了多少提交（逐题说明里的"跨度"）。
- **隐藏测试依赖新名字**：自动扫描了修复里新定义的函数、常量、类名有没有被新测试引用（启发式，可能有漏报和误报，建题时要人工确认）。这一项决定题面要不要补"一句话"。
- **公告是否泄露修法**：逐篇查了公告里的 Patches、Fix、Suggested fix、Remediation、Mitigation、Workarounds、Recommended 段落，以及是否点名文件和行号。2026 年的公告普遍很长（不少 5 千到 4 万字符），多数自带建议补丁，删改工作量比试点时大得多。

所有公告发布日期和修复提交日期都已核对，落在 2026-09-08 至 2026-12-08 之内（修复最早 09-14，公告最晚 12-07）。所有项目都是多年的人工维护项目；个别修复可能有 AI 辅助（例如 coraza 仓库里有 AGENTS.md），已在对应条目注明。

## 2. 总览

正式候选 20 道，全部是捆绑题（每道 2 至 13 个公告），另有 7 个备选。

| 语言 | 正式候选 |
|---|---|
| C | AH01 c-ares、AH02 php-src、AH10 Pillow 的 libtiff C 代码 |
| Go | AH03 echo、AH06 pion/dtls、AH19 coraza |
| Java | AH04 async-http-client、AH13 jackson-databind、AH14 snappy-java |
| JS/TS | AH05 handlebars、AH11 node-tar、AH15 node-forge、AH20 DOMPurify |
| Python | AH08 tornado、AH09 authlib、AH16 Pillow PdfParser |
| Ruby | AH12 loofah、AH18 addressable |
| Rust | AH07 zip2 |
| PHP（用户态） | AH17 PhpSpreadsheet |

满足的难度条件（可多选）：
- 3 个以上非测试代码文件或 100 行以上：AH01 至 AH14、AH17 至 AH20（AH15、AH16 代码量小，只靠捆绑和绕过入选）。
- 绕过此前不完整的修复：AH04（GHSA-2jwh 是 CVE-2024-53990 的不完整修复）、AH05（GHSA-8r5x 绕过早先的 CVE 修复）、AH09（GHSA-7vr2 不完整的算法混淆修复）、AH16（GHSA-p4wg 不完整修复）、AH19（3.8.1 又补了 3.8.0 的不完整修复，可另出变体）。
- 公告基本不说问题在代码哪里：AH01（每篇约 1 千字符，只讲 API 场景）、AH06（每篇 1 千到 1.5 千字符，无文件名）、AH12（只讲 API 层现象）、AH05 的两篇、AH13。
- 捆绑：全部 20 道。其中单个提交或单个 PR 内的捆绑：AH03、AH05、AH06、AH08、AH12、AH18、AH20；跨多个提交的捆绑（要核对同一基准）：其余 13 道。

## 3. 排名表

难度高且好构建的排前面。"代码"列 = 非测试代码文件数 / 行数（实测）；"测试"列 = 测试文件数 / 行数（实测，裁剪前）。

| # | 项目 | 语言 | 公告数 | 公告发布 | 修复日期 | 代码 | 测试 | 难度依据 | 构建 | 主要风险 |
|---|---|---|---|---|---|---|---|---|---|---|
| AH01 | c-ares 1.34.9 | C | 8 | 10-20 | 10-19 | 15 / 1336 | 2 / 2489 | 捆绑、大改动、公告不给位置 | CMake + gtest，需 ASan | UAF 只有 ASan 下才稳定失败 |
| AH02 | php-src 9 月安全链 | C | 4（可加 2） | 09-24 | 09-19 | 8 / 326（加 2 个为 9 / 359） | 9 / 716 | 捆绑、跨 3 个扩展 | 编译约 10 至 15 分钟 | 个别测试发大请求体 |
| AH03 | echo v5.4.0 | Go | 7 | 10-28 | 09-27 | 10 / 465 | 10 / 915 | 捆绑（单提交） | go test，秒级 | 公告泄露修法；一个公告的测试依赖新 API |
| AH04 | async-http-client 3.0.14 | Java | 4 | 10-08 | 09-24 | 16 / 566 | 12 / 1609 | 捆绑、含不完整修复 | Maven + Netty | 两个提交的测试用新配置或内部方法 |
| AH05 | handlebars 4.7.10 | JS | 3 | 10-08 | 10-05 | 15 / 600 | 9 / 1167 | 捆绑、含绕过、公告少给位置 | npm | PR 带公告外加固，要裁剪测试 |
| AH06 | pion/dtls v3.1.13 | Go | 4 | 11-30 至 12-02 | 10-16 | 10 / 502 | 8 / 770 | 捆绑、公告不给位置 | go test | 测试是内部单元测试，引用新内部名 |
| AH07 | zip2 9.0.0 | Rust | 4 | 10-29 | 09-14 至 09-18 | 11 / 651（含内联测试） | 3 / 567 | 捆绑 | cargo | 一个公告的原始利用只在 Windows |
| AH08 | tornado 6.5.9 | Python | 3 | 09-30 | 09-14 | 6 / 363 | 8 / 999 | 捆绑（单 PR） | pip + pycurl | 发布 PR 带非公告修复，要裁剪 |
| AH09 | authlib 1.9.0 | Python | 5 | 10-27 | 10-09、10-12 | 9 / 186 | 11 / 681 | 捆绑、含不完整修复 | pip | 一个公告的测试依赖新扩展点 |
| AH10 | Pillow 13.0.0 libtiff | C | 5 | 10-20、10-21 | 10-12 至 10-16 | 4 / 314 | 1 / 224 | 捆绑、C 内存安全 | 源码编译 Pillow | 未初始化内存类测试可能偶然通过 |
| AH11 | node-tar 8.0.0 | TS | 13（可加 6） | 12-01 至 12-07 | 11-27 | 5 / 113（加 DoS 为 7 / 188） | 3 / 494 | 捆绑（公告多） | npm + tap | 代码量小；公告大多给出建议修法 |
| AH12 | loofah 2.25.3 | Ruby | 6 | 11-12 | 11-02 | 3 / 129 | 4 / 244 | 捆绑、公告不给位置 | bundler + nokogiri | 测试含公告外行为；ReDoS 依赖 Ruby 版本 |
| AH13 | jackson-databind | Java | 2 | 09-30 | 09-14、09-15 | 3 / 249 | 3 / 537 | 捆绑、公告短 | Maven | 性能类，要确认基准上测试会失败 |
| AH14 | snappy-java 1.1.10.9 | Java | 3 | 10-27 | 10-03 | 4 / 234 | 1 / 422 | 捆绑 | sbt + 预编译 native 库 | 测试断言具体异常类；sbt 离线缓存 |
| AH15 | node-forge 1.4.1 X.509 | JS | 4 | 10-30、11-10 | 10-27 | 1 / 28 | 3 / 564 | 捆绑（同一函数 4 个洞） | npm | 代码量很小 |
| AH16 | Pillow PdfParser | Python | 4 | 10-20 至 10-22 | 10-02 至 10-12 | 1 / 48 | 1 / 102 | 捆绑、含不完整修复 | 源码编译 Pillow | 代码量小；公告给行号和建议修法 |
| AH17 | PhpSpreadsheet | PHP | 4 | 10-27 | 09-16 | 4 / 100 | 13 / 423 | 捆绑 | composer | 多分支各自打补丁，要选对分支 |
| AH18 | addressable 2.10.0 | Ruby | 4 | 12-01 | 11-22 | 1 / 1214 | 1 / 285 | 捆绑、大改动 | bundler，需 Ruby 3.2 | 计时测试；测试引用新内部名 |
| AH19 | coraza 3.8.0 | Go | 4 | 10-06、10-08 | 09-29、09-30 | 14 / 393 | 13 / 1398 | 捆绑，可出"补全不完整修复"变体 | go test | 提交不在一条线上；测试依赖新内部 API |
| AH20 | DOMPurify 3.4.17 | TS | 3 | 10-22 | 10-12 | 2 / 864 | 3 / 1063 | 捆绑、大改动 | npm + jsdom | 发布 PR 混了大量其它改动 |

## 4. 逐题说明

日期一律是 2026 年。"公告发布"取 GitHub 公告库的发布日（c-ares、php-src 取仓库公告发布日）。

### AH01 c-ares 1.34.9：回调里取消或重配置引发的 UAF 等（C，捆绑 8 个公告）

- **公告**（全部 10-20 发布）：
  - 提交 1、2 修复：[GHSA-mw23-pfg6-2x9r](https://github.com/c-ares/c-ares/security/advisories/GHSA-mw23-pfg6-2x9r)、[GHSA-97vq-4mxv-7vhm](https://github.com/c-ares/c-ares/security/advisories/GHSA-97vq-4mxv-7vhm)、[GHSA-rf6g-ww74-97qh](https://github.com/c-ares/c-ares/security/advisories/GHSA-rf6g-ww74-97qh)、[GHSA-v33j-65h4-4ch8](https://github.com/c-ares/c-ares/security/advisories/GHSA-v33j-65h4-4ch8)、[GHSA-wpr3-8q3r-4q8c](https://github.com/c-ares/c-ares/security/advisories/GHSA-wpr3-8q3r-4q8c)、[GHSA-pj7p-v3cw-hq66](https://github.com/c-ares/c-ares/security/advisories/GHSA-pj7p-v3cw-hq66)（pj7p 还需提交 4）
  - 提交 3 修复：[GHSA-grv7-fq5q-9vfc](https://github.com/c-ares/c-ares/security/advisories/GHSA-grv7-fq5q-9vfc)、[GHSA-wrgc-prmw-27xh](https://github.com/c-ares/c-ares/security/advisories/GHSA-wrgc-prmw-27xh)（查询缓存）
- **修复**（v1.34 分支，10-19，4 个连续提交，中间没有别的提交）：[7f408de](https://github.com/c-ares/c-ares/commit/7f408deb128fbdcce78122322734ffaa01cad9ae)（9 文件 868 行）、[f944c47](https://github.com/c-ares/c-ares/commit/f944c4718fd672c9c0befd65a340abb2ccfc1a31)（9 文件 63 行）、[a211600](https://github.com/c-ares/c-ares/commit/a21160045f9d7039225fa285be7cb1b02173a3a5)（4 文件 304 行）、[13a10dd](https://github.com/c-ares/c-ares/commit/13a10dddbabc30b6fca8e23f9efff73fedba9401)（3 文件 101 行）。基准 = `a2c6fbdecc`（7f408de 的父提交）。
- **规模**：非测试代码 15 文件 1336 行（ares_process.c、ares_conn.c、ares_destroy.c、ares_qcache.c、ares_send.c 等）；测试 2 文件 2489 行（test/ares-test-mock.cc、ares-test-internal.cc，新增几十个 gtest 用例，例如 CancelInSockStateCallbackNoUseAfterFree、ReconfigureInSuccessfulSendNoUseAfterFree、QcacheKeyDistinguishesQuestions）。
- **题面删改**：公告很短，只讲"应用在回调里调用 ares_cancel()/ares_set_servers_csv() 会怎样"，不说代码位置。要删每篇的 Patches 段（只是提交链接）和 Workarounds 段（"回调返回后再取消"之类，会暗示问题场景但不暗示修法，可保留也可删，建议删以免各篇重复）。
- **需补一句**：a211600 的测试 QcacheKeyDistinguishesQuestions 是内部测试，检查缓存键要区分 EDNS 选项等，公告 wrgc 说了现象，建题时核对键的具体组成是否需要在题面写明。新测试里若用到新的内部函数名需裁剪（C 代码未做自动扫描）。
- **构建测试**：CMake，`-DCARES_BUILD_TESTS=ON`，测试用本地 mock DNS 服务器（127.0.0.1），不联网。gtest 是否随仓库提供要在建题时确认，不行就装 Debian 的 libgtest-dev。UAF 类测试在普通构建下可能"碰巧不崩"，必须用 `-fsanitize=address` 构建，修复前才稳定失败。构建应在 5 分钟内。
- **风险**：测试数量多（新增约 2500 行），单次运行时间要实测；部分用例有超时逻辑，6 核 7 GB 下要跑两遍看是否稳定。

### AH02 php-src 9 月安全提交链（C，捆绑 4 个，可加 2 个）

- **公告**（全部 09-24 发布）：[GHSA-fpwc-w8rq-cr92](https://github.com/php/php-src/security/advisories/GHSA-fpwc-w8rq-cr92)（HTTP 流包装器跨域重定向泄露凭据）、[GHSA-rgrp-mwpx-f6rm](https://github.com/php/php-src/security/advisories/GHSA-rgrp-mwpx-f6rm)（SOAP 无限递归）、[GHSA-cj93-vc83-wgqv](https://github.com/php/php-src/security/advisories/GHSA-cj93-vc83-wgqv)（SOAP HTTP 解析整数溢出）、[GHSA-j3wh-g957-2m85](https://github.com/php/php-src/security/advisories/GHSA-j3wh-g957-2m85)（Phar TAR 整数溢出）。可选再加 openssl 的 [GHSA-vvx9-73fr-5jjx](https://github.com/php/php-src/security/advisories/GHSA-vvx9-73fr-5jjx)（SAN 不匹配时回退到 CN）、[GHSA-xr7j-rvgx-xq5p](https://github.com/php/php-src/security/advisories/GHSA-xr7j-rvgx-xq5p)（通配符匹配越界读）。
- **修复**（09-19，同一条线性提交链）：[93eb2fd](https://github.com/php/php-src/commit/93eb2fd6b99b075dd09793f893fe554568b39390)、[15df1f4](https://github.com/php/php-src/commit/15df1f4f0f3fd2dc87bc7a060dbbaf886548da32)、[8078eb1](https://github.com/php/php-src/commit/8078eb1b76ae6d332ac25691685c511070a2ebe8)、[bade9b0](https://github.com/php/php-src/commit/bade9b0bbd45ce9cc18bc40961a4bddeca19d6d8)；可选 [ec773b6](https://github.com/php/php-src/commit/ec773b66cea2d9a3ca61662d4e05b9926dc00fca)、[f35eb42](https://github.com/php/php-src/commit/f35eb420d90965567f26312efa0f2cde464cd951)。这批安全提交从 015c1cf（convert 流过滤器越界，GHSA-88hq）开始，接着 2ebf068（GHSA-62xp）、ec773b6、f35eb42、a7452c1（mysqlnd）、93eb2fd、15df1f4、8078eb1、bade9b0，基准取链首的父提交 `8b13fcc13e`。链中间还有 mysqlnd 等修复，不在本题范围，留在"未修"状态即可。提交位于 PHP 8.x 维护分支，建题时用 `git branch --contains` 定具体分支。
- **规模**：核心 4 个：8 文件 326 行（http_fopen_wrapper.c 109 行、soap 的 php_xml.c 等 4 文件 113 行、php_http.c 19 行、phar/tar.c 等 2 文件 85 行）；测试 9 个 .phpt 共 716 行。加 openssl 后 9 文件 359 行。
- **题面删改**：这批公告没有 Patches 或建议修法段落，但点名了函数和文件（如 cleanup_xml_node()、get_http_body()、phar_tar_number()，并附 php-8.5.10 源码链接），位置是公开的。链接可以保留或改成纯文字。难度主要来自四个扩展各修一处且都要过测试。
- **需补一句**：fpwc 的测试要求跨域重定向时去掉 Authorization、Cookie、Proxy-Authorization 三个头（公告列了这三个，基本够）；rgrp 的测试含 href 链和 href 环两种（公告提到 href 和深度常量 SOAP_MAX_XML_DEPTH，常量名是修复里新加的，测试若断言错误消息要在题面给出消息文本）；j3wh 的三个测试（longlink、size、typeflag）要核对期望的报错文本。
- **构建测试**：`./buildconf && ./configure --enable-soap --with-openssl --enable-phar ...`，6 核约 10 至 15 分钟，适合预编译进镜像；用 `run-tests.php` 跑指定 .phpt。HTTP 测试用 PHP 自带的本地测试服务器，不联网。
- **风险**：cj93 的原版测试要发约 2 GiB 的 chunked 请求体，PHP-8.4 分支随后有提交 3aedde0 把测试改轻（"make GHSA-cj93-vc83-wgqv test lean and reliable"），隐藏测试应换用轻量版本。php-src 仓库大（完整克隆数 GB），镜像里只放导出的源码树。

### AH03 echo v5.4.0（Go，单提交捆绑 7 个公告）

- **公告**（全部 10-28 发布）：[GHSA-99jh-6h7p-pp36](https://github.com/advisories/GHSA-99jh-6h7p-pp36)（反向代理转发伪造 X-Real-IP）、[GHSA-r7w9-592q-9vg4](https://github.com/advisories/GHSA-r7w9-592q-9vg4)（MethodOverride 绕过 CSRF）、[GHSA-h9g5-28mm-hx3g](https://github.com/advisories/GHSA-h9g5-28mm-hx3g)（JSONP 回调 XSS）、[GHSA-375p-5qhx-8wq4](https://github.com/advisories/GHSA-375p-5qhx-8wq4)（%2F 绕过静态文件路由守卫）、[GHSA-v753-g4cw-jm48](https://github.com/advisories/GHSA-v753-g4cw-jm48)（控制字符前缀开放重定向）、[GHSA-3pmx-cf9f-34xr](https://github.com/advisories/GHSA-3pmx-cf9f-34xr)（编码 .. 绕过静态路由保护）、[GHSA-2ffq-g2xg-c22p](https://github.com/advisories/GHSA-2ffq-g2xg-c22p)（无条件信任转发协议头）。
- **修复**：[fc41009](https://github.com/labstack/echo/commit/fc410094b2f3415cf2bf5204082137b205bfd5af)（09-27，v5 主线，"Merge commit from fork"），基准 `e804f422d2`。v4 线有对应提交 b838391（9 文件 456 行），二选一。
- **规模**：非测试代码 10 文件 465 行（context.go、echo.go、新文件 scheme.go 134 行、middleware 下 proxy/static/slash/secure/method_override 等）；测试 10 文件 915 行。
- **题面删改**：这组公告泄露最多，每篇都要删 Patches，以及 Recommended、Remediation、Suggested fix、Workarounds 段（里面有完整修法甚至代码）。公告正文还点名文件和行号（如 middleware/proxy.go:338-405、middleware/slash.go:144），要决定是否保留：保留则难度只剩"7 处都改对"，删掉则接近"公告不给位置"。
- **需补一句**：
  - h9g5：测试 TestContextJSONP_callbackValidation 逐条检查回调名语法（允许空、JS 标识符、点分路径；拒绝 `a[0]`、非 ASCII、首字符是数字等），并期望新错误值 `ErrInvalidJSONPCallback`。删掉 Patches 后题面必须写明允许的语法和这个错误名。
  - 2ffq：测试依赖新 API（`SchemeExtractor`、`ExtractSchemeDirect`、`ExtractSchemeFromHeaders`、`LegacySchemeExtractor`），属于"照接口做功能"。建议去掉 2ffq 只出 6 个，或在题面给出完整接口说明。
- **构建测试**：纯 Go，`go mod download` 后离线，测试几秒。
- **风险**：小。替换方案：v4.16.1/v5.4.1 的第二批（[3fb0ba7](https://github.com/labstack/echo/commit/3fb0ba7e17645bb65611e2a08875d0a2f65c421f) 4 文件 225 行、[1855061](https://github.com/labstack/echo/commit/1855061e572ae9dab727c811d8382f266bfbaaec) 4 文件 184 行，共 6 个公告，10-23 发布，10-22 修复）也可单独成题。

### AH04 async-http-client 3.0.14（Java，跨 4 个连续提交捆绑 4 个公告）

- **公告**（全部 10-08 发布）：[GHSA-v2j5-22fr-j62r](https://github.com/advisories/GHSA-v2j5-22fr-j62r)（连接池跨 NTLM/Negotiate/代理身份共享）、[GHSA-x8v2-478q-2hvg](https://github.com/advisories/GHSA-x8v2-478q-2hvg)（WebSocket permessage-deflate 解压炸弹）、[GHSA-p2jm-6hj6-9rjg](https://github.com/advisories/GHSA-p2jm-6hj6-9rjg)（明文 HTTP 能种下或覆盖 Secure cookie）、[GHSA-2jwh-9rmr-j4xf](https://github.com/advisories/GHSA-2jwh-9rmr-j4xf)（CookieStore 覆盖调用方显式 Cookie 头，公告自述是 CVE-2024-53990 的不完整修复）。
- **修复**（09-24，线性链 fd97636 → d3bb4d6 → 6ec7ee4 → b61637f）：[fd97636](https://github.com/AsyncHttpClient/async-http-client/commit/fd9763620725126c1c8bb0af1ceb9a7523099a5f)、[d3bb4d6](https://github.com/AsyncHttpClient/async-http-client/commit/d3bb4d68b41acf5d3ab7541afa9fdfe7ec3ba054)、[6ec7ee4](https://github.com/AsyncHttpClient/async-http-client/commit/6ec7ee45034d154f502852a962d2891746fb82c1)、[b61637f](https://github.com/AsyncHttpClient/async-http-client/commit/b61637f30327f314b7693418f12ce141ac6b2b30)。基准 `7dc5bbc2d0`。
- **规模**：非测试代码 16 文件 566 行（PrincipalScopedPartitionKey、SpnegoEngine、ThreadSafeCookieStore、NettyRequestFactory、ChannelManager 等，含 1 行默认配置 ahc-default.properties）；测试 12 文件 1609 行。
- **题面删改**：每篇的 Patches 段写出了修法（如"池键带上 realm 全部字段的摘要"），要删；Workarounds 可留。公告不点文件，但 Details 段点了类名（ThreadSafeCookieStore 等）。
- **需补一句**：
  - x8v2：测试调用新配置 `setWebSocketMaxDecompressedFrameSize` / `getWebSocketMaxDecompressedFrameSize`（公告 Patches 段写了名字和属性 `org.asynchttpclient.webSocketMaxDecompressedFrameSize`），删 Patches 后题面要给出这个设置名、默认值和超限时的行为。
  - v2j5：测试 PrincipalScopedPartitionKeyTest 直接测内部类，并调用新方法 `proxyHopIsPerConnection`，要么裁掉这些用例只留 ProxyHopIdentityPoolTest、SocksRedirectPoolIdentityTest 这类端到端测试，要么给出方法名。
- **构建测试**：Maven，Netty，测试用本地 Jetty/Netty 服务器；建镜像时 `mvn dependency:go-offline` 并预编译。只跑隐藏测试类，几分钟内。
- **风险**：AHC 整套测试很慢，回归检查只跑相关模块的测试类。

### AH05 handlebars 4.7.10（JS，单 PR 捆绑 3 个公告，含绕过）

- **公告**（全部 10-08 发布）：[GHSA-p8wg-vrv2-v86f](https://github.com/advisories/GHSA-p8wg-vrv2-v86f)（自有属性检查绕过导致 JS 注入）、[GHSA-8r5x-fm3f-whwj](https://github.com/advisories/GHSA-8r5x-fm3f-whwj)（compile 的 AST 类型混淆，标题即"bypass of CVE-2026-339…"）、[GHSA-xw65-4hp5-5hc7](https://github.com/advisories/GHSA-xw65-4hp5-5hc7)（预编译模板内联进 script 标签不安全）。
- **修复**：[PR #2185](https://github.com/handlebars-lang/handlebars.js/pull/2185)（10-05 合并到 4.x 分支，9 个提交），基准 `d069c1caf1`。
- **规模**：非测试代码 15 文件 600 行（compiler.js 187 行、code-gen.js、javascript-compiler.js、新文件 node-types.js、visitor.js、runtime.js、helpers/each.js、internal/proto-access.js、precompiler.js 等）；测试 9 文件 1167 行。
- **题面删改**：三篇都没有 Patches 段，只有 Workarounds（可留）。p8wg、8r5x 不点文件；xw65 点了 lib/handlebars/compiler/code-gen.js。这是少有的"公告基本不说位置"的大题。
- **需补一句**：PR 还带了公告外的加固（each 对迭代器的惰性处理和 return() 关闭、空白控制线性时间、Visitor 只分派已知节点类型、超大数字字面量编译等），对应测试要裁掉。8r5x 的测试要求对非法 AST（非整数 depth、非字符串 StringLiteral 值、非数组 parts 等）抛异常，建题时核对是否断言异常消息，若是则题面给出消息或改测试只查"抛出"。
- **构建测试**：npm 安装后用 mocha 跑 spec（仓库 4.x 分支用 grunt 组织测试，建题时确认可直接用 mocha 跑单个 spec 文件）。
- **风险**：spec/whitespace-control.js 新增"线性时间"用例依赖计时，属于公告外内容，正好裁掉。

### AH06 pion/dtls v3.1.13（Go，单 PR 捆绑 4 个公告，公告不给位置）

- **公告**：[GHSA-7c2r-jhm9-43vf](https://github.com/advisories/GHSA-7c2r-jhm9-43vf)（握手签名方案混淆可冒充对端，11-30）、[GHSA-jm57-r6vj-mwg9](https://github.com/advisories/GHSA-jm57-r6vj-mwg9)（握手缓存无上限，12-02）、[GHSA-jp25-wc3w-p9xp](https://github.com/advisories/GHSA-jp25-wc3w-p9xp)（超大 RSA 密钥耗 CPU，12-02）、[GHSA-qpgj-64qg-5m4r](https://github.com/advisories/GHSA-qpgj-64qg-5m4r)（重复验证客户端证书耗 CPU，12-02）。
- **修复**：[PR #1229](https://github.com/pion/dtls/pull/1229)（10-16 合并到 v3 分支，9 个提交，标题 "oss scanner fixes v3 and webrtc"），基准 `240a1390bb`。
- **规模**：非测试代码 10 文件 502 行（flight4handler.go 235 行、crypto.go、handshake_cache.go、flight0/2/3/5handler.go、conn.go、errors.go、state.go）；测试 8 文件 770 行。
- **题面删改**：公告每篇只有 Summary、Details、Impact，1 千到 1.5 千字符，不写文件和修法，可以几乎原样用。
- **需补一句**：测试大多是 flight handler 的内部单元测试，自动扫描发现引用了新内部名 `maxPeerRSAKeyBits`、`negotiateClientHello`；errors.go 新增了错误值，测试可能断言。题面要给出 RSA 密钥位数上限（以测试为准）和这些错误名，或者把测试改写成只经公开 API 的握手测试。PR 里还有 TestEarlyApplicationDataDoesNotBlockFinished、TestServerKeyExchangeCurveOffer 等看起来不属于这 4 个公告的测试，要逐条对应后裁剪。
- **构建测试**：纯 Go，秒级。
- **风险**：同期 [PR #1234](https://github.com/pion/dtls/pull/1234)（2 个"客户端认证绕过"公告 GHSA-hhpj-h56m-9f2p、GHSA-cqhp-ggp7-58qj，12 文件 318 行）测试只有 20 行，不建议并入。

### AH07 zip2 9.0.0（Rust，跨提交捆绑 4 个公告）

- **公告**（全部 10-29 发布）：[GHSA-q7v9-x93c-xqv3](https://github.com/advisories/GHSA-q7v9-x93c-xqv3)（符号链接目标长度无上限）、[GHSA-9hj8-73fh-9963](https://github.com/advisories/GHSA-9hj8-73fh-9963)（legacy Shrink/Reduce/Implode 解码器按声明大小分配）、[GHSA-hjqx-j4rw-g7xv](https://github.com/advisories/GHSA-hjqx-j4rw-g7xv)（extract 写到解压目录外，旧候选 A11）、[GHSA-8hxf-qr8p-62x4](https://github.com/advisories/GHSA-8hxf-qr8p-62x4)（AES 条目提前 EOF 绕过 HMAC）。
- **修复**：[PR #984](https://github.com/zip-rs/zip2/pull/984)（09-14）、[PR #991](https://github.com/zip-rs/zip2/pull/991)（09-16）、[09c030e](https://github.com/zip-rs/zip2/commit/09c030eab56e8db8fb3c1c33f554407b30bad8fa)（09-17）、[ec265db](https://github.com/zip-rs/zip2/commit/ec265db0b0602f8ffb9479327397bddefb7e2216)（09-18）。同一主线，跨度 12 个提交，基准 = PR #984 合并提交 a543a1f 的父提交 `5a4f79868c`。
- **规模**：11 文件 651 行，其中 src/path.rs 的 287 行含内联单元测试，纯代码约在 500 行上下（未精确拆分）；集成测试 3 文件 567 行（tests/extract_symlink.rs、tests/aes_encryption.rs、tests/legacy_oversized_declared_size.rs）。
- **题面删改**：q7v9、8hxf 有 Suggested remediation 段要删；hjqx 2.5 万字符，正文含利用细节，点名 src/path.rs 等。
- **需补一句**：legacy 解码器测试需要 `legacy-zip` feature，grade.sh 要带上；新测试基本走公开 API（自动扫描未发现依赖新名字）。
- **构建测试**：cargo，预先 `cargo fetch` 和 `cargo build --tests --all-features`。
- **风险**：hjqx 的原始利用是 Windows 路径前缀（`D:\`、UNC），Linux 上只有符号链接逃逸部分可测；path.rs 里的 Windows 前缀单测在 Linux 上可能被 cfg 掉，隐藏测试以 tests/extract_symlink.rs 为准。

### AH08 tornado 6.5.9（Python，单 PR 捆绑 3 个公告）

- **公告**（全部 09-30 发布）：[GHSA-c2m8-h5v5-343r](https://github.com/advisories/GHSA-c2m8-h5v5-343r)（StaticFileHandler 跟随符号链接出根目录）、[GHSA-chx6-46f5-w4vp](https://github.com/advisories/GHSA-chx6-46f5-w4vp)（CurlAsyncHTTPClient 不限响应大小，解压炸弹）、[GHSA-3hv7-mjh2-fv65](https://github.com/advisories/GHSA-3hv7-mjh2-fv65)（查询参数个数无上限）。
- **修复**：[PR #3719](https://github.com/tornadoweb/tornado/pull/3719)（"Release 6.5.9"，09-14 合并到 branch6.5，13 个提交），基准 `0f55a57bdd`。
- **规模**：非测试代码 6 文件 363 行（curl_httpclient.py 175 行、web.py 100 行、http1connection.py、iostream.py、httputil.py）；测试 8 文件 999 行。
- **题面删改**：chx6 有 Suggested fix，3hv7 有 Recommended（含代码和 `max_num_fields` 取值），要删。
- **需补一句**：3hv7 删掉 Recommended 后，题面要写明参数个数上限的数值和超限时的行为（以 test_max_query_arguments 为准）；chx6 的测试检查 curl 客户端遵守 `max_body_size` 且超限报什么错（测试里出现 HTTPError、HTTPInputError、新内部类 `_CurlStreamingBuffer`），题面要说明超限时的异常类型和状态码，并裁掉直接测 `_CurlStreamingBuffer` 的用例。
- **构建测试**：需要 pycurl（装 libcurl4-openssl-dev 后编译），测试全用本地服务器。
- **风险**：发布 PR 还含公告外修复（1xx 响应个数限制、iostream read_until_close 错误处理、循环引用测试），http1connection_test、iostream_test、simple_httpclient 的 1xx 用例、circlerefs_test 要裁掉。

### AH09 authlib 1.9.0（Python，2 个 PR 捆绑 5 个公告，含不完整修复）

- **公告**（全部 10-27 发布）：PR #945 修 [GHSA-7vr2-2fgp-9w7p](https://github.com/advisories/GHSA-7vr2-2fgp-9w7p)（"incomplete algorithm-confusion fix"，带前缀的公钥仍可当 HMAC 密钥）、[GHSA-q686-2qmg-hqc7](https://github.com/advisories/GHSA-q686-2qmg-hqc7)（OpenID 隐式授权检查原始 scope）、[GHSA-fch4-3c6x-j4gc](https://github.com/advisories/GHSA-fch4-3c6x-j4gc)（JWT bearer 接受错误 audience）；PR #949 修 [GHSA-c5mf-xmp2-59rc](https://github.com/advisories/GHSA-c5mf-xmp2-59rc)（ID token 自带 nonce_supported 关掉 nonce 校验）、[GHSA-x4rv-c3wx-4cr8](https://github.com/advisories/GHSA-x4rv-c3wx-4cr8)（JAR 的 request_uri 未校验即抓取，SSRF）。
- **修复**：[PR #945](https://github.com/authlib/authlib/pull/945)（10-09）、[PR #949](https://github.com/authlib/authlib/pull/949)（10-12），都合并到 main，中间隔 9 个提交。基准 = PR #945 的 base `d42f8482bb`。
- **规模**：非测试代码 9 文件 186 行（oct_key.py、jwt_bearer.py、oidc 的 implicit.py/hybrid.py、rfc9101/authorization_server.py、sync_openid.py 等）；测试 11 文件 681 行。
- **题面删改**：7vr2、q686 有 Suggested remediation，c5mf 有 Remediation（含代码），要删。各篇都点了文件和行号。
- **需补一句**：x4rv 的修复新加了扩展点，测试引用 `OpenIDJWTAuthenticationRequest`、`get_client_request_uris`、`validate_request_uri`，属于新接口。要么题面给出这三个名字的签名和语义，要么去掉 x4rv 只出 4 个。fch4 的测试期望错误码 `invalid_grant`（公告写了），q686 测试检查自定义 token 生成器拿到的是允许的 scope，建题时核对。
- **构建测试**：pip 安装测试依赖（flask、django、starlette、httpx 等），全部本地。
- **风险**：两个 PR 之间的 9 个提交若改了同一文件，reference.patch 要以 #949 合并后的状态减去中间无关改动，建题时核对。

### AH10 Pillow 13.0.0 的 libtiff C 代码（C，跨提交捆绑 5 个公告）

- **公告**：[GHSA-c6hw-5grf-ff96](https://github.com/advisories/GHSA-c6hw-5grf-ff96) 和 [GHSA-q45j-58j2-45rg](https://github.com/advisories/GHSA-q45j-58j2-45rg)（TiffDecode 越界读和未初始化像素，10-20，同一提交修）、[GHSA-462x-pgg6-55fp](https://github.com/advisories/GHSA-462x-pgg6-55fp)（分块 TIFF copy4 越界读，10-20）、[GHSA-332p-7hrc-92wf](https://github.com/advisories/GHSA-332p-7hrc-92wf)（写 BytesIO 时 _tiffWriteProc 堆溢出，10-21）、[GHSA-xvh5-g6gv-559v](https://github.com/advisories/GHSA-xvh5-g6gv-559v)（libtiff 编码器按错误调用约定传标签值，10-21）。
- **修复**：[1d4773e](https://github.com/python-pillow/Pillow/commit/1d4773e6cea0c4a2814e6d4cdc099bbcf56da6ce)（10-12）、[76869ef](https://github.com/python-pillow/Pillow/commit/76869efdbbf2ad7dccd7536520fb61b7a00ab61e)（10-14）、[11582e5](https://github.com/python-pillow/Pillow/commit/11582e5ffbdceb973d5ee593f3105af5a9852b40)（10-16）、[af56ace](https://github.com/python-pillow/Pillow/commit/af56ace297b0991d02988fcc2ea933e4824b4fb3)（10-16）。主线跨度 46 个提交，基准 `713aef8764`。
- **规模**：非测试代码 4 文件 314 行（src/encode.c 215 行、src/libImaging/TiffDecode.c、TiffDecode.h、TiffImagePlugin.py）；测试 1 文件 224 行（Tests/test_file_libtiff.py）。
- **题面删改**：公告极长（2.8 万到 4.2 万字符），含 Suggested fix 和"附带补丁"描述、精确行号，要大幅删改，只留现象和复现。
- **需补一句**：测试是确定性的输出比较（例如 BytesIO 输出必须和写文件的字节一致、短 JPEG 条带剩余行必须清零），公告说了"泄露未初始化内存"但没说"应当清零"，题面补一句"未解码的行应为 0"。自动扫描未发现测试依赖新名字。
- **构建测试**：从源码编译 Pillow（apt 装 libtiff-dev、libjpeg-dev、zlib 等），几分钟；pytest 只跑 test_file_libtiff.py 相关用例。
- **风险**：未初始化内存类测试在基准上可能偶然读到 0 而通过，task-check 的"空补丁必须失败"要多跑几次，或用 ASan 构建。46 个提交跨度内若有改动同一函数的提交，参考补丁要手工合成。

### AH11 node-tar 8.0.0（TS，跨提交捆绑 13 个公告，可加 6 个）

- **公告**（12-01 至 12-07 发布）：
  - 符号链接逃逸 7 个（[23b3681](https://github.com/isaacs/node-tar/commit/23b368128b6cf7d4c26f2e302c0e4a82f70a6e3d) 修）：[GHSA-3wwj-8j6r-q339](https://github.com/advisories/GHSA-3wwj-8j6r-q339)、[GHSA-4pf9-5fpx-xmr6](https://github.com/advisories/GHSA-4pf9-5fpx-xmr6)、[GHSA-6wwr-g865-f46r](https://github.com/advisories/GHSA-6wwr-g865-f46r)、[GHSA-gvrf-jx37-rjv5](https://github.com/advisories/GHSA-gvrf-jx37-rjv5)、[GHSA-hqgx-p3r3-2cfg](https://github.com/advisories/GHSA-hqgx-p3r3-2cfg)、[GHSA-jmj2-9c5q-vw73](https://github.com/advisories/GHSA-jmj2-9c5q-vw73)、[GHSA-mhqm-9wj8-w7r4](https://github.com/advisories/GHSA-mhqm-9wj8-w7r4)
  - PAX 解析差异 6 个（[f351e5b](https://github.com/isaacs/node-tar/commit/f351e5b4a8916bc8c8f821d0ad926a17d26ea237) 修）：[GHSA-ffhw-4r4q-5cwv](https://github.com/advisories/GHSA-ffhw-4r4q-5cwv)、[GHSA-mpg7-vg3p-wc3m](https://github.com/advisories/GHSA-mpg7-vg3p-wc3m)、[GHSA-p96f-8xj2-g85p](https://github.com/advisories/GHSA-p96f-8xj2-g85p)、[GHSA-qv2w-fc3h-pm27](https://github.com/advisories/GHSA-qv2w-fc3h-pm27)、[GHSA-rgjp-p5j7-w36x](https://github.com/advisories/GHSA-rgjp-p5j7-w36x)、[GHSA-wpwg-r92p-fjjh](https://github.com/advisories/GHSA-wpwg-r92p-fjjh)
  - 可选 DoS 6 个（[73b352e](https://github.com/isaacs/node-tar/commit/73b352e0010d6c99794ea7374800816a46d3bdb2) 修）：GHSA-25mm-r35j-6hgm、GHSA-98v3-7xjr-fg83、GHSA-72fp-85cc-g945、GHSA-xm6h-2993-3ch9、GHSA-343g-5v7x-x325、GHSA-5qxq-cgm8-6j7r
- **修复**：11-27，同一条线（23b3681 → f351e5b → … → 73b352e，跨度 5 个提交）。基准 `606d111ddb`。
- **规模**：符号链接加 PAX：5 文件 113 行（unpack.ts、pax.ts、read-entry.ts、parse.ts、header.ts）；测试 3 文件 494 行。加 DoS：7 文件 188 行，测试 4 文件 721 行。
- **题面删改**：多篇有 Suggested Fix（ffhw 直接给出一行补丁）、点名 file:line，要删。13 个公告描述的现象高度重叠，题面可合并成两段（"符号链接逃逸"和"PAX 解析差异"），保留每篇的复现。
- **需补一句**：自动扫描未发现测试依赖新名字。PAX 测试里"全局 PAX 头的 linkpath 被忽略""本地值优先于全局值"等规则，公告分散提到，合并题面时要逐条保留。
- **构建测试**：npm + tap，秒级。
- **风险**：代码量小，难度主要来自 13 个现象要一一覆盖。8.0.0 是大版本，同期 [da66090](https://github.com/isaacs/node-tar/commit/da66090c7a44b2140bd4a6343c478a8e411e1aa7)（10 文件 1072 行，解压比限制）改了 API，不要并入。

### AH12 loofah 2.25.3（Ruby，单 PR 捆绑 6 个公告）

- **公告**（全部 11-12 发布）：[GHSA-h6v6-rg66-fqj4](https://github.com/advisories/GHSA-h6v6-rg66-fqj4)（HTML5 清洗器属性值未转义导致 mXSS）、[GHSA-jcff-cj73-4w4f](https://github.com/advisories/GHSA-jcff-cj73-4w4f)（data:text&sol;html 被当安全）、[GHSA-mf2j-8f84-cc9q](https://github.com/advisories/GHSA-mf2j-8f84-cc9q)（SVG 本地引用检查 ReDoS）、[GHSA-m3x9-938q-5767](https://github.com/advisories/GHSA-m3x9-938q-5767)（CSS url() 用转义括号绕过）、[GHSA-p9wj-w8xq-vjx6](https://github.com/advisories/GHSA-p9wj-w8xq-vjx6)（javascript&#x3a 被当安全）、[GHSA-345x-3rq2-jfrm](https://github.com/advisories/GHSA-345x-3rq2-jfrm)（SVG textPath/mpath 绕过本地引用限制）。
- **修复**：[PR #324](https://github.com/flavorjones/loofah/pull/324)（11-02 合并到 main，12 个提交），基准 `9ddde405f4`。
- **规模**：非测试代码 3 文件 129 行（html5/scrub.rb 118 行、safelist.rb、loofah.rb；已扣除 .rubocop.yml 2 行）；测试 4 文件 244 行。
- **题面删改**：公告每篇 1 千到 1.6 千字符，只写 API 层现象（`Loofah::HTML5::Scrub.allowed_uri?`、`scrub_css`），Mitigation 只写"升级"，无需删修法。
- **需补一句**：测试里有公告外的行为，例如"CSS 函数名只在 Unicode 大小写折叠下匹配白名单时也要拒绝""删掉不安全函数后保留属性其余部分（期望 `margin:0;`）""含引号的字符串被删后保留其余部分"，要么裁掉，要么在题面写明。自动扫描发现测试引用新方法 `scrub_attribute_value`、`prefixed_attribute_name`，需裁剪或给出。
- **构建测试**：bundler，nokogiri 用预编译 gem；minitest 秒级。
- **风险**：mf2j 的 ReDoS 在 CRuby 3.2 以上本就是线性时间（公告原话），在新版 Ruby 上基准测试可能不失败，要么装旧 Ruby，要么该条只测输出不测时间。PR 同时去掉了旧 Ruby 支持（gemspec、CI），基准要用能跑旧版本的 Ruby 时注意兼容。

### AH13 jackson-databind（Java，2 个连续提交捆绑 2 个公告）

- **公告**（全部 09-30 发布）：[GHSA-wv8q-qhhj-9h54](https://github.com/advisories/GHSA-wv8q-qhhj-9h54)（缓存每个未知类型 ID，内存增长）、[GHSA-cxp5-3px4-pw24](https://github.com/advisories/GHSA-cxp5-3px4-pw24)（前向引用补全二次方复杂度）。
- **修复**：[2870d1d](https://github.com/FasterXML/jackson-databind/commit/2870d1d6dc1b7e1c07ee11dd5b04ab71cddbb577)（09-14）、[37ad9b8](https://github.com/FasterXML/jackson-databind/commit/37ad9b81712cbb9fb62c2d2c1813593252a24b67)（09-15），连续提交，基准 `f3c95dcf72`。修复版本覆盖 2.18 至 3.2 多条线，建题时确认这两个提交所在分支。
- **规模**：非测试代码 3 文件 249 行（TypeDeserializerBase.java 44 行、CollectionDeserializer.java 101 行、MapDeserializer.java 104 行；已扣除 release-notes 15 行）；测试 3 文件 537 行。
- **题面删改**：公告 2.5 千字符左右，无修法段；wv8q 点了字段 `TypeDeserializerBase._deserializers`。
- **需补一句**：TypeIdCacheGrowthTest 区分"有 defaultImpl 时缓存""不报错且无 defaultImpl 时不缓存""由 problem handler 解析出的不缓存"几种情况，公告只说了第一种，题面要补全规则。cxp5 的测试名是解析顺序正确性（reverseOrderResolution…），要确认它在基准上确实失败而不只是慢；若只是慢，需要 grade.sh 加超时。
- **构建测试**：Maven，预下载依赖，只跑这几个测试类。
- **风险**：性能类修复的测试可能在基准上"慢但通过"。

### AH14 snappy-java 1.1.10.9（Java，2 个 PR 捆绑 3 个公告）

- **公告**（全部 10-27 发布）：[GHSA-gwq9-9ffj-mvrv](https://github.com/advisories/GHSA-gwq9-9ffj-mvrv)（uncompress*Array 堆溢出，旧候选 A12）、[GHSA-q233-g92q-qxp6](https://github.com/advisories/GHSA-q233-g92q-qxp6)（声明的解压长度不受限，内存分配）、[GHSA-xqrx-qh46-34m7](https://github.com/advisories/GHSA-xqrx-qh46-34m7)（arrayCopy 和流读写不查范围，JVM 崩溃）。
- **修复**：[PR #739](https://github.com/xerial/snappy-java/pull/739)、[PR #741](https://github.com/xerial/snappy-java/pull/741)（10-03，#741 的 base 就是 #739 的合并提交），基准 `b68e18dd4d`。
- **规模**：非测试代码 4 文件 234 行（Snappy.java 198 行、SnappyFramedInputStream、SnappyInputStream、SnappyOutputStream）；测试 1 文件 422 行（SnappyBoundsCheckTest）。
- **题面删改**：Patches 段写了修法（拒绝非元素大小整数倍的长度、拒绝负长度和超过理论上限的长度），要删。
- **需补一句**：测试断言具体异常类型：SnappyIOException（解压类）、IllegalArgumentException、IndexOutOfBoundsException（范围检查），以及 maxCompressedLength 溢出时的行为。题面要写明每类错误抛什么异常。扫描还发现测试调用新方法 `checkElementRange`，需裁剪。
- **构建测试**：sbt 项目，仓库内带预编译 native 库，修复只在 Java 层；sbt 离线需要建镜像时预热 ivy/coursier 缓存，比 Maven 麻烦。
- **风险**：sbt 首次构建慢，镜像里要预先 `sbt test:compile`。

### AH15 node-forge 1.4.1 的 X.509 证书链校验（JS，跨提交捆绑 4 个公告）

- **公告**：[GHSA-5x38-2vff-x55p](https://github.com/advisories/GHSA-5x38-2vff-x55p)（用废弃 OID 的 basicConstraints 绕过，10-30）、[GHSA-4487-j8r4-4g2f](https://github.com/advisories/GHSA-4487-j8r4-4g2f)（校验会从 CA 存储删掉同名证书，10-30）、[GHSA-h46v-rmh6-fq4f](https://github.com/advisories/GHSA-h46v-rmh6-fq4f)（无 keyUsage 的 CA 不执行 pathLenConstraint，11-10）、[GHSA-9wg5-mj3p-v49q](https://github.com/advisories/GHSA-9wg5-mj3p-v49q)（用签发者的 RSA 签名方案校验子证书，11-10）。
- **修复**（10-27，同一条安全提交链）：[58c06bc](https://github.com/digitalbazaar/forge/commit/58c06bc251856b409c30ecb35a93f5f6c9bbc84a)、[696db92](https://github.com/digitalbazaar/forge/commit/696db92348623e88cc63c35f0a89ede481d55ad0)、[c7f4261](https://github.com/digitalbazaar/forge/commit/c7f42614d5166a77ddf11ce174b2601b14f6956b)、[f655560](https://github.com/digitalbazaar/forge/commit/f6555609bd30f442fbfacd543155928ceccf98d0)。1.4.1 的约 17 个安全提交都在同一时间戳的一条链上，基准取链首的父提交（PR #1163 的 base `723240415b`）。
- **规模**：非测试代码 1 文件 28 行（lib/x509.js）；测试 tests/unit/x509.js 共 416 行，另有 tests/pocs 下 2 个 PoC 脚本。
- **题面删改**：每篇的 Patches 段一句话就是修法，要删。
- **需补一句**：自动扫描未发现测试依赖新名字。5x38 要写明"只认 OID 2.5.29.19 的 basicConstraints"是期望行为还是修法：这句在 Patches 里，删掉后题面需要给出"废弃 OID 2.5.29.10/2.5.29.13 不应被当作 basicConstraints"。
- **构建测试**：npm，mocha，秒级。
- **风险**：代码量很小，难度只来自 4 个独立判断都要找对。可作为难度梯度里偏低的一档。

### AH16 Pillow PdfParser（Python，跨提交捆绑 4 个公告，含不完整修复）

- **公告**：[GHSA-mrfp-p49p-3hf2](https://github.com/advisories/GHSA-mrfp-p49p-3hf2)（页树 DAG 共享节点资源耗尽，10-22）、[GHSA-f2g6-542v-9j58](https://github.com/advisories/GHSA-f2g6-542v-9j58)（rewrite_pages 在 Parent 环上死循环，10-21）、[GHSA-254f-3936-288h](https://github.com/advisories/GHSA-254f-3936-288h)（get_value 和 linearize_page_tree 无限递归，10-21）、[GHSA-p4wg-p73j-c528](https://github.com/advisories/GHSA-p4wg-p73j-c528)（页树或 trailer 链递归，标题即"incomplete fix"，10-20）。
- **修复**：[6f0e7ee](https://github.com/python-pillow/Pillow/commit/6f0e7ee1f9c2fe227906f8a4b926e6622b702bc7)（10-02）、[b3ebf20](https://github.com/python-pillow/Pillow/commit/b3ebf20c694f2f12537a629c30229a1d5a53f777)（10-05）、[94cb11c](https://github.com/python-pillow/Pillow/commit/94cb11c44ff7345414da17ebfea1598a529ad9cd)（10-05）、[e2ae7ea](https://github.com/python-pillow/Pillow/commit/e2ae7eacad6de68c37eb28b633a97bebacf2c5bf)（10-12）。主线跨度 83 个提交，基准 `53286b8074`。同批的 GHSA-jg86（f6a8525）没有测试，不纳入。
- **规模**：非测试代码 1 文件 48 行（src/PIL/PdfParser.py）；测试 1 文件 102 行（Tests/test_pdfparser.py）。
- **题面删改**：f2g6 有 2.2 万字符和 Suggested fix，mrfp 有 Remediation，都要删；各篇给出行号。
- **需补一句**：测试期望遇到环或过深嵌套时抛什么异常（公告提到 PdfFormatError 和 RecursionError），要在题面写明应抛 PdfFormatError 还是其它。
- **构建测试**：需编译 Pillow，但修复只在 Python 文件。
- **风险**：4 个 bug 在同一文件的相邻函数，难度偏低；若 AH10 已入选，两题共用一个 Pillow 镜像。

### AH17 PhpSpreadsheet（PHP，捆绑 4 个公告）

- **公告**（全部 10-27 发布）：[GHSA-2phh-27fw-q4gc](https://github.com/advisories/GHSA-2phh-27fw-q4gc)（Drawing::setPath 跟随重定向绕过 SSRF 白名单）、[GHSA-j2w7-387v-m2rq](https://github.com/advisories/GHSA-j2w7-387v-m2rq)（ODS number-rows-repeated 无上限）、[GHSA-3x94-m842-937c](https://github.com/advisories/GHSA-3x94-m842-937c)（ISO-2022 转义序列绕过 XmlScanner）、[GHSA-rxj4-h86g-25gc](https://github.com/advisories/GHSA-rxj4-h86g-25gc)（双重编码 unentity() 绕过 XmlScanner）。
- **修复**：[980b5c2](https://github.com/PHPOffice/PhpSpreadsheet/commit/980b5c294493856f1a25754f1e8a1d2185b93738)（09-16，"Security Patches"）加 rxj4 另需 [89f455c](https://github.com/PHPOffice/PhpSpreadsheet/commit/89f455c133e1a7e2d4abfadc43ce29eb7450d781)（09-16）。修复版本 1.30.7、2.1.19、2.4.8、3.10.8、5.10.0 分别在不同分支打了补丁（另有 2999938、9a0b486、da13f40 等），建题时要确认 980b5c2 和 89f455c 在同一分支，取前者的父提交 `e07a620870`。
- **规模**：非测试代码 4 文件 100 行（Reader/Ods.php、Reader/Xml.php、Security/XmlScanner.php、Worksheet/Drawing.php）；测试 13 文件 423 行（含二进制样本）。
- **题面删改**：2phh 有 Suggested Fix（直接给出 `follow_location => 0`），要删；各篇点名文件和函数。
- **需补一句**：j2w7 的测试 BadRepeatsTest 期望超限时的具体行为（抛异常还是截断），题面要写明。
- **构建测试**：composer 安装后 phpunit；SSRF 测试（ServerTest）用本地 PHP 内置服务器，不联网，建题时确认端口和启动方式。
- **风险**：多分支补丁容易选错基准。

### AH18 addressable 2.10.0（Ruby，单提交捆绑 4 个 ReDoS 公告）

- **公告**（全部 12-01 发布）：[GHSA-jrfq-gw62-2f3j](https://github.com/advisories/GHSA-jrfq-gw62-2f3j)、[GHSA-grhv-8jgq-r74x](https://github.com/advisories/GHSA-grhv-8jgq-r74x)、[GHSA-xfg6-27c4-wr4r](https://github.com/advisories/GHSA-xfg6-27c4-wr4r)、[GHSA-xj9m-f88p-5j38](https://github.com/advisories/GHSA-xj9m-f88p-5j38)（URI 模板 match/extract 在不同模板形状下的 ReDoS）。
- **修复**：[576662e](https://github.com/sporkmonger/addressable/commit/576662e4791df3cfd17c944041a98f516d3c0734)（11-22，"Match templates in linear time on every Ruby"），基准 `ebe911f862`。
- **规模**：非测试代码 1 文件 1214 行（lib/addressable/template.rb，等于重写匹配器）；测试 1 文件 285 行（spec/addressable/template_match_spec.rb）。
- **题面删改**：没有修法段，Workarounds 只说升级 Ruby 或限长，可保留。
- **需补一句**：测试引用新内部名 `LINEAR_TIME_CHECKED`、`assemble_regexp`、`linear_time`、`template_parts`，要裁成纯行为测试（match/extract 结果与原正则一致，且在限时内完成）。
- **构建测试**：bundler + rspec。
- **风险**：ReDoS 只在没有正则记忆化的 Ruby 上出现（MRI 3.3 以下、JRuby、TruffleRuby），容器必须装 Ruby 3.2 才能让基准失败；测试用 Timeout 计时，6 核共享机器上可能抖动，需要放宽阈值并跑多次。

### AH19 coraza 3.8.0（Go，跨提交捆绑 4 个公告）

- **公告**：[GHSA-6r3q-mjv7-xr8m](https://github.com/advisories/GHSA-6r3q-mjv7-xr8m)（ArgumentLimit 静默丢弃参数，10-06）、[GHSA-prpw-wwv7-xjjr](https://github.com/advisories/GHSA-prpw-wwv7-xjjr)（审计日志 CRLF 注入，10-06）、[GHSA-5gj4-9gm7-2fx2](https://github.com/advisories/GHSA-5gj4-9gm7-2fx2)（JSON 键冲突，10-08）、[GHSA-pc5q-qfxp-ggqv](https://github.com/advisories/GHSA-pc5q-qfxp-ggqv)（jsDecode 八进制转义差一，10-08）。
- **修复**：[146c2f7](https://github.com/corazawaf/coraza/commit/146c2f79f39ad16f13787e7d67ad400f8d8cb9a3)、[a307932](https://github.com/corazawaf/coraza/commit/a3079325547c7c1e08522aed4d6468f25d080e25)、[f9b7afd](https://github.com/corazawaf/coraza/commit/f9b7afdbcedce7ad814663eaee2e342578ea3bb2)（09-29）、[5f577a5](https://github.com/corazawaf/coraza/commit/5f577a548aeb9ca836122df4258f93ef6cfab38a)（09-30）。修复在私有 fork 里开发后合并，这几个提交不在一条直线上（GitHub compare 对它们返回 500），基准要在本地 `git log --graph` 手工确定，可能需要取 v3.7.x 标签再逐个 cherry-pick。
- **规模**：非测试代码 14 文件 393 行（已扣除 coraza.conf-recommended 26 行配置）；测试 13 文件 1398 行。
- **题面删改**：公告是这批里最长的之一（6r3q 约 1.9 万字符、5gj4 约 1.7 万），含 Fix、Mitigation、Resolution 段和代码，要大幅删改。
- **需补一句**：146c2f7 新增配置和内部 API，测试引用 `TotalValues`、`ParseQueryOrdered`、`ArgumentsLimitReached`、`flattenBytesFactor`、`KeyValue`；a307932 测试引用新 `logEscaper`。要么裁成只走 WAF 公开接口的集成测试（json_integration_test、transaction_test 里的用例），要么给出名字。
- **构建测试**：纯 Go。
- **风险**：基准难定、测试改写量大，排在后面。另一个变体：以 v3.8.0 为基准，出"补全不完整修复"题（3.8.1 的 [814e189](https://github.com/corazawaf/coraza/commit/814e1898e083d2ff2ceb644382d0da17e930f93f) 对应 GHSA-6gcq-wc29-5xf2，加上 6r3q、5gj4 公告里"3.8.0 的修复不完整"的补充部分），代码量更小但正好是"绕过此前修复"类型。coraza 仓库有 AGENTS.md，修复可能有 AI 辅助。

### AH20 DOMPurify 3.4.17（TS，单 PR 捆绑 3 个公告）

- **公告**（全部 10-22 发布）：[GHSA-cg2g-xh64-v4q7](https://github.com/advisories/GHSA-cg2g-xh64-v4q7)（SAFE_FOR_TEMPLATES 在 shadow root 里被拆开的模板表达式绕过）、[GHSA-mrv2-3pqr-j5jr](https://github.com/advisories/GHSA-mrv2-3pqr-j5jr)（IN_PLACE 模式下钩子删除父节点导致漏检）、[GHSA-c6gr-qvv4-5v3f](https://github.com/advisories/GHSA-c6gr-qvv4-5v3f)（XHTML 解析模式下 SMIL attributeName=href 检查被跳过）。
- **修复**：[PR #1672](https://github.com/cure53/DOMPurify/pull/1672)（"release: 3.4.17"，10-12 合并到 3.x，1 个提交），基准 `b9b9d80f7e`。
- **规模**：非测试代码 2 文件 864 行（src/purify.ts 828 行、src/utils.ts 36 行；已扣除 osv-scanner.toml 44 行，dist 产物不计）；测试 3 文件 1063 行（test/test-suite.js 新增 936 行）。
- **题面删改**：cg2g、mrv2 有 Suggested fix，要删；cg2g 给出 src/purify.ts 行号。
- **需补一句**：测试引用内部名（`_sanitizeShadowDOM` 等），且发布 PR 混入依赖升级、其它修复和重构，936 行新测试要逐条对应到 3 个公告再裁剪。
- **构建测试**：npm，`test:jsdom` 在 Node 里用 jsdom 跑，不需要浏览器（建题时确认 3.x 分支的脚本名）。
- **风险**：裁剪工作量大；修复以重构形式出现，参考补丁不能直接用 PR diff，要剔除 dist、CI、依赖改动。

## 5. 备选（目前不推荐，理由已测）

| 项目 | 公告 | 修复 | 代码 | 测试 | 不推荐的原因 |
|---|---|---|---|---|---|
| soupsieve 3.0.2 | [GHSA-7g44-g9rc-x53w](https://github.com/advisories/GHSA-7g44-g9rc-x53w)（嵌套伪类无限递归，11-13） | [PR #306](https://github.com/facelessuser/soupsieve/pull/306)（09-26） | 7 / 1179 | 4 / 148 | 单公告；新测试主要测 pickle、相等性、哈希碰撞等重构带来的新行为，和公告关系弱 |
| pyasn1 0.6.5 | 4 个二次方复杂度 DoS（10-30） | [PR #132](https://github.com/pyasn1/pyasn1/pull/132)（10-27） | 2 / 116 | 5 / 324 | 测试只查解码结果、不计时，基准上可能"慢但通过"，需额外写计时测试 |
| zip2 9.0.5 | [GHSA-m665-v7pm-7grj](https://github.com/advisories/GHSA-m665-v7pm-7grj)（双头不一致解析差异，10-28） | [8068ab4](https://github.com/zip-rs/zip2/commit/8068ab480ccf8daa7411424e365fcdbe6d09443e)（10-16） | 7 / 492 | 2 / 888 | 修复是新增一个默认关闭的选项（测试有 legacy 行为用例），等于照接口做功能 |
| rustls 0.23.46 | 3 个公告（10-27） | [PR #3354](https://github.com/rustls/rustls/pull/3354)（10-13，回移 PR） | 22 / 1155（含内联测试） | 3 / 669 | 回移 PR 混入大量非公告修复；主线对应 PR #3297、#3299 没有测试 |
| aiohttp cookie 上限 | [GHSA-5pv8-vvhc-h7jv](https://github.com/advisories/GHSA-5pv8-vvhc-h7jv)（11-16）、[GHSA-2g87-pp6c-29x5](https://github.com/advisories/GHSA-2g87-pp6c-29x5)（10-19） | [PR #13930](https://github.com/aio-libs/aiohttp/pull/13930)、[6963ee0](https://github.com/aio-libs/aiohttp/commit/6963ee0befec1502b6bb7b4db6c72d044c08f4fa)（10-04） | 3 / 686 | 5 / 1681 | 带 breaking 变更说明，测试依赖新上限参数。另外 aiohttp 11-16 还有一批 9 个公告（解析器、WebSocket、multipart 等），未深查，可作为补充来源 |
| echo 第二批 | 6 个公告（10-23） | 3fb0ba7、1855061（10-22） | 8 / 409 | 10 / 1060 | 可作为 AH03 的替换题，不宜同时入选（同一仓库同一代码区域） |
| coraza 3.8.1 补全 | GHSA-6gcq 等 | 814e189 等（09-30 至 10-02） | 小 | 小 | 见 AH19 变体 |

## 6. 已排除

- **旧 candidates.md 的 A1 至 A4、A6 至 A10、A13、A14**：都是 2 到 4 个文件的单点修复，按新标准不算难题。旧 A5（c-ares 未初始化内存）、A11（zip2 路径穿越）、A12（snappy-java）已分别并入 AH01、AH07、AH14 的捆绑。
- **nltk（48 个公告）、filelock（49 个公告）**：数量多但多为单文件小改，且同一函数的修复层层叠加，难以选出互相独立又同时存在于一个基准上的 2 到 4 个。
- **Pillow 13.0.0 其余约 30 个公告**：多为 5 到 30 行的单点修复，只有上面两组适合捆绑。
- **pypdf（约 20 个公告）**：测试大量依赖运行时从网上下载样本 PDF，离线不可用。
- **mongoose**：测试需要 MongoDB 服务。**Next.js、Payload、Backstage、Storybook、Ghost、SvelteKit、Nuxt**：巨型 monorepo，构建重，单题镜像体积大。**vLLM、LangGraph、Docling、LMCache**：依赖 GPU 或大模型相关依赖。
- **h2o（10-23 和 12-08 两批共 32 个公告）、FreeRDP、ImageMagick、libheif、radare2**：只看了公告列表，没有深查；h2o 的 12-08 批次就在窗口最后一天，测试框架依赖大量 Perl 模块，ImageMagick 和 FreeRDP 的修复通常不带回归测试。若 C 语言题不够，h2o 10-23 批次可以再查。

## 7. 这个赛道难在哪里

1. **真正"难"的修复很少单独出现**：窗口内 100 行以上、3 个文件以上的安全修复，大多是"发布 PR"或"Merge commit from fork"，把好几个公告和公告外的加固打包在一起。所以几乎所有正式候选都是捆绑题，建题时要逐条把测试对应到公告并裁掉公告外的部分。
2. **公告泄露修法比试点时严重得多**：2026 年的公告普遍很长（不少过万字符），自带 Suggested fix、补丁代码、文件和行号。"公告不说位置"的只有 c-ares、pion/dtls、loofah、handlebars 的两篇等少数。
3. **隐藏测试常依赖新接口或内部名**：echo、async-http-client、authlib、pion/dtls、addressable、coraza、DOMPurify 都有测试直接引用修复中新加的函数、配置或常量。题面要补接口说明或改写测试，补多了又降低难度。
4. **DoS 类测试不稳定**：ReDoS 和二次方复杂度的修复，测试要么计时（会抖动），要么只查结果（基准上会"慢但通过"），还有的依赖运行时版本（Ruby 3.3 起正则记忆化让 loofah、addressable 的 ReDoS 消失）。
5. **语言分布不均**：PHP 用户态和 Rust 合格的各只有一道（PhpSpreadsheet、zip2）；C 语言靠 c-ares、php-src 和 Pillow 的 C 扩展，纯 C/C++ 项目的公告多数不在 GitHub 公告库里，需要逐个仓库查，且很多修复不带测试。
6. **跨提交捆绑的基准**：c-ares、php-src、async-http-client、jackson、node-tar、zip2 的提交是干净的线性链；Pillow 两组跨 46 到 83 个提交，coraza 的提交不在一条线上，基准和参考补丁都要手工合成。
