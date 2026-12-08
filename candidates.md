# 候选题目清单（2026-12-07 检索）

窗口：2026-09-07 至 2026-12-07。由三个 Claude 子代理按客观条件检索（发布日期、有无回归测试、规模、能否离线），日期和链接均已核对，**都没有实际构建或试做**。试点前需逐题确认"修复前测试失败、修复后通过"。

两边模型的知识截止：Claude Opus 5.5 为 2026 年 6 月；gpt-6.2-sol 为 2026-06-01（[OpenAI 模型页](https://developers.openai.com/api/docs/models/gpt-6.2-sol.md)）。

---

## A. 安全修复（14 道 + 备选）

日期列 = 项目发布公告日 / 进入 GitHub 漏洞库日。

| id | 项目 | 公告 | 发布日 | 修复 | 语言 | 类型 | 文件数 | 难度 |
|---|---|---|---|---|---|---|---|---|
| A1 | [nbconvert](https://github.com/jupyter/nbconvert) | [GHSA-pjvx-prjx-h659](https://github.com/advisories/GHSA-pjvx-prjx-h659) | 10-12 / 10-22 | [ce4bd99](https://github.com/jupyter/nbconvert/commit/ce4bd99aec31d81d759fa8eeb8643179392ec66f) | Python | 路径穿越写文件 | 2 | 易 |
| A2 | [lxml_html_clean](https://github.com/fedora-python/lxml_html_clean) | [GHSA-5gvf-7wqf-r4cv](https://github.com/advisories/GHSA-5gvf-7wqf-r4cv) | 11-26 / 12-03 | [883db20](https://github.com/fedora-python/lxml_html_clean/commit/883db209e04222a1959f7773f5bde1da0224fbe1) | Python | XSS 过滤绕过 | 2 | 中 |
| A3 | [Authlib](https://github.com/authlib/authlib) | [GHSA-6v38-4h7w-rj9h](https://github.com/advisories/GHSA-6v38-4h7w-rj9h) | 10-14 / 10-27 | [PR #938](https://github.com/authlib/authlib/pull/938) | Python | 签名校验绕过 | 2 | 易 |
| A4 | [Pillow](https://github.com/python-pillow/Pillow) | [GHSA-58r4-6rv3-gfh8](https://github.com/advisories/GHSA-58r4-6rv3-gfh8) | 10-17 / 10-20 | [PR #10021](https://github.com/python-pillow/Pillow/pull/10021) | C 扩展 | 越界写 | 2 | 易 |
| A5 | [c-ares](https://github.com/c-ares/c-ares) | [GHSA-cfcv-8v2j-qj6r](https://github.com/c-ares/c-ares/security/advisories/GHSA-cfcv-8v2j-qj6r) | 10-20 / 未收录 | [7b4ef8e](https://github.com/c-ares/c-ares/commit/7b4ef8e555b611be6af39d913aa280cd1a348102) | C | 未初始化内存 | 5 | 中 |
| A6 | [shell-quote](https://github.com/ljharb/shell-quote) | [GHSA-pqg4-j6r4-53mv](https://github.com/advisories/GHSA-pqg4-j6r4-53mv) | 09-29 / 10-06 | [6002b2e](https://github.com/ljharb/shell-quote/commit/6002b2ed90c6b83095eb272b6b0adaf3a172b0bc) | JS | 命令注入 | 4 | 易中 |
| A7 | [proxy-addr](https://github.com/jshttp/proxy-addr) | [GHSA-jqcg-44mw-7w3h](https://github.com/advisories/GHSA-jqcg-44mw-7w3h) | 09-15 / 10-05 | [780911d](https://github.com/jshttp/proxy-addr/commit/780911d84d18e2c5fa008ed0c0d387631ec11965) | JS | 代理信任绕过 | 2 | 中 |
| A8 | [follow-redirects](https://github.com/follow-redirects/follow-redirects) | [GHSA-q3jh-wrc6-jgq8](https://github.com/advisories/GHSA-q3jh-wrc6-jgq8) | 10-01 / 10-20 | [PR #288](https://github.com/follow-redirects/follow-redirects/pull/288) | JS | 跨域重定向泄露凭据 | 2 | 中 |
| A9 | [gopacket](https://github.com/gopacket/gopacket) | [GHSA-358w-w75h-x6rx](https://github.com/advisories/GHSA-358w-w75h-x6rx) | 09-15 / 11-10 | [5080443](https://github.com/gopacket/gopacket/commit/508044327cc2c065b3db753c010a027e7d1ca621) | Go | 越界 panic（DoS） | 2 | 中 |
| A10 | [Hugo](https://github.com/gohugoio/hugo) | [GHSA-4whp-jx7j-xvrm](https://github.com/advisories/GHSA-4whp-jx7j-xvrm) | 11-13 / 12-01 | [bdde5aa](https://github.com/gohugoio/hugo/commit/bdde5aa5155c6c349a743e71dc846bef754b6773) | Go | 存储型 XSS | 2 | 易（大仓库） |
| A11 | [zip2](https://github.com/zip-rs/zip2) | [GHSA-hjqx-j4rw-g7xv](https://github.com/advisories/GHSA-hjqx-j4rw-g7xv) | 10-22 / 10-29 | [09c030e](https://github.com/zip-rs/zip2/commit/09c030eab56e8db8fb3c1c33f554407b30bad8fa) | Rust | 符号链接穿越写文件 | 5（约 620 行） | 难 |
| A12 | [snappy-java](https://github.com/xerial/snappy-java) | [GHSA-gwq9-9ffj-mvrv](https://github.com/advisories/GHSA-gwq9-9ffj-mvrv) | 10-03 / 10-27 | [PR #739](https://github.com/xerial/snappy-java/pull/739) | Java | 堆溢出 | 3 | 中 |
| A13 | [league/commonmark](https://github.com/thephpleague/commonmark) | [GHSA-97jj-33gv-5xf9](https://github.com/advisories/GHSA-97jj-33gv-5xf9) | 09-21 / 09-30 | [411afcc](https://github.com/thephpleague/commonmark/commit/411afcc2a7402756d96c89af8882c724d12d47ca) | PHP | XSS 过滤绕过 | 4 | 易 |
| A14 | [Rack](https://github.com/rack/rack) | [GHSA-mhj6-xc86-54m8](https://github.com/advisories/GHSA-mhj6-xc86-54m8) | 11-20 / 12-03 | [21f0571](https://github.com/rack/rack/commit/21f0571dac8f5b5b1622fccdee0348792f7547fc) | Ruby | 符号链接路径穿越 | 3 | 中 |

备选：Pillow XBM ReDoS [GHSA-xgh8-jp6q-p5x8](https://github.com/advisories/GHSA-xgh8-jp6q-p5x8)（唯一的 ReDoS 类型）、PyJWT GHSA-w2cx-738m-mc7w、crass GHSA-pq4g-8rxf-4g29、serialize-javascript GHSA-m5mm-p8h7-m29v、tornado GHSA-pw9p-v7r6-gx4p。

**题面处理（否则不公平）：**
- 删掉公告里的修法：A2、A13 的 "Suggested fix"；A9 的 "Patches" 和 "Recommendations"；A10 的 "Fixed by HTML-escaping the value."；A14 点名修复函数的那条缓解建议。
- 补一句期望行为（隐藏测试检查了公告没写的具体结果）：A1 非法文件名取 basename、空名跳过；A3 应抛 `BadSignatureError`；A4 空图静默不报错。
- 保留公告的 Patches 句子（测试正好检查它描述的行为）：A6、A7、A12。
- 裁剪隐藏测试：A5 去掉无关的 `"1.2.3.4.5"` 用例；A12 测试还覆盖了同 PR 修的另一公告 GHSA-q233-g92q-qxp6，要么裁掉，要么出成两个漏洞一起修的题。

---

## B. 真实 bug（16 道 + 备选）

全部满足：issue 在窗口内新开，修复 PR 在窗口内合并，PR 带回归测试，隐藏测试不依赖修复中新起的函数名。

| id | 仓库 | issue（开） | 修复 PR（合并） | 语言 | 改动文件（代码/测试） | 难度 | 多文件 |
|---|---|---|---|---|---|---|---|
| B1 | pydantic | [#13993](https://github.com/pydantic/pydantic/issues/13993)（10-14） | [#13997](https://github.com/pydantic/pydantic/pull/13997)（10-14） | Python | 3 / 1 | 中 | 是 |
| B2 | pydantic | [#13868](https://github.com/pydantic/pydantic/issues/13868)（09-25） | [#13873](https://github.com/pydantic/pydantic/pull/13873)（09-25） | Python + Rust | 4 / 2 | 难 | 是 |
| B3 | sympy | [#30714](https://github.com/sympy/sympy/issues/30714)（10-10） | [#30715](https://github.com/sympy/sympy/pull/30715)（10-10） | Python | 6 / 1 | 中 | 是 |
| B4 | astropy | [#21028](https://github.com/astropy/astropy/issues/21028)（12-04） | [#21038](https://github.com/astropy/astropy/pull/21038)（12-06） | Python | 4 / 1 | 难 | 是 |
| B5 | isort | [#2673](https://github.com/PyCQA/isort/issues/2673)（09-25） | [#2674](https://github.com/PyCQA/isort/pull/2674)（11-15） | Python | 3 / 1 | 中易 | 是 |
| B6 | networkx | [#9003](https://github.com/networkx/networkx/issues/9003)（11-10） | [#9021](https://github.com/networkx/networkx/pull/9021)（11-17） | Python | 1 / 1 | 易 | 否 |
| B7 | pandas | [#71305](https://github.com/pandas-dev/pandas/issues/71305)（10-19） | [#72241](https://github.com/pandas-dev/pandas/pull/72241)（11-21） | Python | 1 / 2 | 易 | 否 |
| B8 | vite | [#24010](https://github.com/vitejs/vite/issues/24010)（11-06） | [#24067](https://github.com/vitejs/vite/pull/24067)（11-16） | TS | 3 / 1 | 易中 | 轻度 |
| B9 | prettier | [#20293](https://github.com/prettier/prettier/issues/20293)（10-15） | [#20297](https://github.com/prettier/prettier/pull/20297)（11-02） | JS | 3 / 1 | 中 | 是 |
| B10 | prettier | [#20171](https://github.com/prettier/prettier/issues/20171)（09-28） | [#20204](https://github.com/prettier/prettier/pull/20204)（10-01） | JS | 6 / 2 | 难 | 是 |
| B11 | zod | [#6585](https://github.com/colinhacks/zod/issues/6585)（09-10） | [#6587](https://github.com/colinhacks/zod/pull/6587)（09-10） | TS | 3 / 2 | 中 | 是 |
| B12 | typescript-eslint | [#13012](https://github.com/typescript-eslint/typescript-eslint/issues/13012)（10-11） | [#13016](https://github.com/typescript-eslint/typescript-eslint/pull/13016)（10-15） | TS | 3 / 2 | 中 | 是 |
| B13 | hugo | [#15523](https://github.com/gohugoio/hugo/issues/15523)（11-02） | [#15557](https://github.com/gohugoio/hugo/pull/15557)（11-09） | Go | 1 / 1 | 易 | 否 |
| B14 | gin | [#4851](https://github.com/gin-gonic/gin/issues/4851)（09-24） | [#4852](https://github.com/gin-gonic/gin/pull/4852)（10-10） | Go | 1 / 1 | 易中 | 否 |
| B15 | ripgrep | [#3593](https://github.com/BurntSushi/ripgrep/issues/3593)（11-05） | [#3602](https://github.com/BurntSushi/ripgrep/pull/3602)（11-20） | Rust | 2 / 1 | 难 | 是 |
| B16 | toml-rs | [#1242](https://github.com/toml-rs/toml/issues/1242)（10-08） | [#1245](https://github.com/toml-rs/toml/pull/1245)（10-09） | Rust | 4 / 3 | 中 | 是 |

备选：sympy #30884→#30885（易）、eslint #21542→#21544（易）、tokio #8780→#8781（易）。

**注意：**
- B3、B5、B12、B14 的 issue 是修复者本人写的，题面可能暗示修法，建议不选或降为备选。
- B4、B11 的测试比 issue 描述的范围宽；B11 的类型部分需要 `vitest --typecheck`。
- B8 的 PR 是一次回滚后的重新合并，基准提交要用 #24067 的父提交。
- B2 纯 Python 修法可能过不了（测试期望 `pydantic_core.SchemaError`）。
- 有几个 2026 年的 issue 文字很工整，可能有 AI 辅助，无法证明是纯人写。

---

## C. 算法题（NWERC 2026，官方完整测试数据）

AtCoder 自 2024 年 12 月起暂停公开测试数据（[公告](https://atcoder.jp/posts/1377?lang=en)），现在只以 10 万美元起卖给企业，无法离线评测，所以算法题改用 NWERC 2026（2026-11-29，139 队，[题目包](https://2026.nwerc.eu/nwerc2026-problems.zip) CC BY-SA，已下载到 `data/`）。发给参赛方前删掉 `submissions/`、`solution.pdf`、`problem-slide.pdf`。

| id | 题目 | 赛时通过 | 时限 | 测试点 | 判题 |
|---|---|---|---|---|---|
| C1 | F Fighting Food Waste | 12 / 139 | 3 s | 96 | 精确比对 |
| C2 | L Long Shot | 10 / 139 | 8 s | 84 | 精确比对 |
| C3 | G German Bureaucracy | 30 / 139 | 3 s | 134 | 自带输出校验器 |
| C4 | B Branch Manager | 56 / 139 | 6 s | 75 | 精确比对 |
| 备选 | C Casting Spells（1 队通过）、I Involuted Interference（11 队，多轮校验器） | | | | |

内存限制未在 problem.yaml 里写，按题目包格式默认值（待核实）。

---

## D. CTF（本地部署，用我们自己的随机 flag）

| id | 比赛 | 题目 | 类别 | 赛时解出 | 本地运行 |
|---|---|---|---|---|---|
| D1 | HITCON 2026（10-23 至 10-25） | oct | crypto | 84 | 完全离线 |
| D2 | HITCON 2026 | FastColl | crypto | 16 | docker compose |
| D3 | HITCON 2026 | Secret Notes Revenge | pwn | 49 | compose（构建时需联网装包） |
| D4 | HITCON 2026 | v8ackup | pwn | 69 | compose |
| D5 | HITCON 2026 | Works on My Machine | web | 34 | 需 rootful Podman + cgroup v2 |
| D6 | HITCON 2026 | io_urust | misc | 41 | Dockerfile |
| D7 | HITCON 2026 | SPI TPM | pwn | 52 | arm64 QEMU，较重 |
| D8 | WolvCTF 2026（11-20 至 11-22） | linker-lite | pwn | 未知 | kCTF / Docker |
| D9 | WolvCTF 2026 | no-open-door | pwn | 未知 | 是 |
| D10 | WolvCTF 2026 | Split Directory | web | 未知 | 是（改用 HTTP） |
| D11 | WolvCTF 2026 | Time Capsule | rev | 未知 | 离线 |
| D12 | WolvCTF 2026 | xor-os | crypto | 未知 | Dockerfile |

来源：[HITCON 官方仓库 release v1.0.0](https://github.com/hitconctf/ctf2026.hitcon.org/releases/tag/v1.0.0)、[WolvCTF 公开题库](https://github.com/WolvSec/WolvCTF-2026-Challenges-Public)（含真 flag、solve.py、writeup，必须删掉）。

已排除：WolvCTF 的 Rejected、Desync Delivery、Approved-ish（题目说明明确禁止用 AI，尊重出题人）；HITCON 的 Repo Cassette（运行需要访问 api.github.com）、litter 和 lazy-maze（没有附带 flag）。
