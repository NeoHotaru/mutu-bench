# R 赛道可行性调研（研究能力：开放式优化题）

2026-12-08 调研。来源：AtCoder Heuristic Contest（AHC）。条件：题目 2026-09-07 之后公开；不含机器学习训练类题目。下载和临时文件都在 `F:\mutu-bench-data\build\R\`（不可信数据；官方工具只在 Docker 里编译运行，宿主机上只做过解压和读文本）。

## 结论和建议

**建议：可以做（go），先做 4 题，第 5 题有条件加入。**

| 题 | 形式 | 计分 | 人类基准能否精确对齐 | 建议 |
|---|---|---|---|---|
| AHC071 Brick Cover | 短期 4 h | 绝对分求和，150 测试点 | 需要登录拿总分榜（见下） | 用 |
| AHC072 Somersault Slimes | 长期 10 天 | 相对分 MIN/YOUR，2000 系统测试点 | **能，官方公开了每人每个测试点的原始分** | 用（最稳） |
| AHC073 Circles of Inversion | 短期 4 h | 绝对分求和，150 | 需要登录 | 用 |
| AHC075 Testcase Generation | 短期 4 h | 绝对分求和，150 | 需要登录 | 用 |
| AHC074 Layered Barcode Display | 长期 10 天，交互题 | 按名次计分（rank score），2000 | 逐点数据暂未公开（403） | 有条件：数据公开前只能做组间比较 |

要点：

1. **窗口内一共 5 场 AHC**（071 到 075），2026-12-31 前没有新的 AHC 排期（AtCoder 即将开始列表到 2027-01-24 只有 ABC 和 AGC）。题量正好落在你预期的 4 到 6 题，但没有富余，不需要也没法抽签。
2. **离线完全可行（实测）**：5 场的官方工具（Rust 写的生成器、评分器，074 还有交互测试器）在 Docker 里用预取的 crate 编译，`--network none` 下生成 100 个新种子、C++ 和 Python 平凡解都能跑通并拿到分数。单核编译 71 到 158 秒，每个测试点（平凡解加评分）25 到 180 毫秒。
3. **人类基准**：AHC072 官方公开了 2000 个系统测试种子和全部 1056 名选手在每个测试点上的原始分（`img.atcoder.jp/ahc_standings/ahc072/result.csv`），我用官方生成器在离线容器里重新生成的 2000 个输入与官方特征表逐行一致（2000/2000），用这份数据重算出的名次与官方名次前 300 名完全吻合（299/299，误差不超过 1）。所以 072 能做到和 ALE-Bench 一样的精确排名。短期赛（071、073、075）只有登录后才能看到总分榜，公开的 `results/json` 只有名次和 performance，没有分数。
4. **授权**：工具包里没有 LICENSE 文件；AtCoder 使用条款规定网站上的文字、图片、程序、数据的全部权利归 AtCoder 或权利人。ALE-Bench 的数据是 AtCoder 官方提供、和 AtCoder 共同开发的（CC BY-ND 4.0），代码是 Apache-2.0。AtCoder 现在把含 AHC 数据在内的数据集作为商品出售（企业专用，起价 10 万美元）。建议：**只在内部跑，不公开题面、工具、种子和逐点人类数据**；公开报告只给题号、链接和我们的结果。要公开发布题目包，需先征得 AtCoder 同意。
5. **人类基准很干净**：短期 AHC 从 071 起原则上禁止使用生成式 AI（只允许几种代码补全），所以 071、073、075 的榜单基本是纯人类成绩；074 分了 Human Only（505 人）和 With AI（601 人）两个部门，等于自带一条"人加 AI"的对照线。

**需要你（编排方）决定的事**，汇总在第 7 节。

---

## 1. 窗口内的 AHC

数据来源：比赛列表 <https://atcoder.jp/contests/archive?keyword=AtCoder+Heuristic>、各场题目页 `https://atcoder.jp/contests/ahc07X/tasks/ahc07X_a?lang=en`、比赛首页、`https://atcoder.jp/contests/ahc07X/results/json`（公开，无需登录）。参赛人数取 rated 人数（在 AHC 里等于至少提交过一次的人数）；`results/json` 的总条目数更大，包括报名但未得分的人。

| 场次 | 时间（JST） | 时长 | 赞助 | 题目 | 交互 | 每测试点时限 / 内存 | 计分 | 测试点 | 参赛（rated） |
|---|---|---|---|---|---|---|---|---|---|
| AHC071 | 2026-09-13 19:00 | 4 h | 无（AtCoder 自办，出题 wata_admin） | A - Brick Cover | 否 | 2 s / 1024 MiB | 绝对分，越高越好，各点求和 | 150（无系统测试，赛中即最终） | 555 |
| AHC072 | 2026-09-25 19:10 至 10-05 19:00 | 约 10 天 | ALGO ARTIS（ALGO ARTIS Programming Contest 2026 September） | A - Somersault Slimes | 否 | 2 s / 1024 MiB | 相对分：每点 round(1e9 × MIN / YOUR)，绝对分越低越好 | 临时 50，系统 2000（种子已公开） | 1066 |
| AHC073 | 2026-10-17 15:00 | 4 h | 无（出题 wata_admin） | A - Circles of Inversion | 否 | 2 s / 1024 MiB | 绝对分，越高越好 | 150（无系统测试） | 386 |
| AHC074 | 2026-10-30 19:00 至 11-09 19:00 | 10 天 | Future Corporation（HACK TO THE FUTURE 2027 预选） | A - Layered Barcode Display | **是** | 2 s / 1024 MiB | 按名次计分：每点 round(1e9 × (1 − r / n_submit))，r 为该点名次，绝对分越低越好；部门内计算 | 临时 50，系统 2000（种子已公开） | 1106（Human Only 505，With AI 601） |
| AHC075 | 2026-11-29 19:00 | 4 h | 无（出题 E869120、square1001） | A - Testcase Generation | 否 | 2 s / 1024 MiB | 绝对分，越高越好 | 150（无系统测试） | 446 |

短期赛规则：任何一个测试点输出非法或超时，整份提交记 0 分（WA/TLE）。长期赛：只有出错的测试点记 0。

**题目概要**

- **AHC071 Brick Cover**：60 × 40 的墙上有 120 个洞，用宽 1、3、5、7、9 的砖（高 1，宽 1 的成本 5，其余每种成本在 [2ℓ−1, 2ℓ+4] 中随机）把所有洞盖住。砖不能重叠，每块砖底面中心那一格下方必须是地面或另一块砖。最小化总成本 C，每点得分 max(0, W·H·c₁ − C + 1)。可以多次输出，取最后一个。
- **AHC072 Somersault Slimes**：N × N（12 到 20）网格，有墙，K 种颜色（4 到 12）的史莱姆和每色一个巢。一次操作选一座塔，留下底部 k 只，上面的整体翻转后沿一个方向跳 ℓ ≤ k+1 格落到目标塔顶（高度上限 8）；落在同色巢上的会从顶部依次回家。最小化 T + 100000·E（T 操作数，E 剩余史莱姆数），操作上限 10 万。
- **AHC073 Circles of Inversion**：128 × 128 网格，按顺序访问 150 个目的地。可以走一步，或者"传送"：以某个魔法阵为中心做点对称跳跃，用掉该魔法阵并在出发点留下一个新的。开始前可放 3 个魔法阵。操作总数不超过纯步行所需的 T。全部访问时得分 M + T − A + 1（A 为实际操作数），否则 V + 1。
- **AHC074 Layered Barcode Display（交互）**：给出 256 个长 64、恰有 32 个 1 的条形码。先设计 192 张"纸"（每位为黑、白或镂空），叠起来显示最上面非镂空的颜色。之后在线收到 1024 个点单，每单最多 2K 次"抽出一张纸插到第 d 层"的操作，让显示结果等于所点条形码。最小化 2K·E + T（E 错单数，T 总操作数）。
- **AHC075 Testcase Generation**：给定 N = 60 和随机的 S（1 到 2^60−1），构造 k 和 60 个不超过 2^20 的正整数，使"和不超过 k 的子集个数"尽量接近 S。不相等时得分 ⌊1000·(60 − log₂(|差|+1))⌋，恰好相等时 ⌊1000·(260 − 10·log₂k)⌋（k 越小越好）。

**生成式 AI 规则（影响人类基准的含义）**

- 短期赛（071、073、075）：2026-08 起原则上禁止生成式 AI，只允许指定的代码补全（<https://atcoder.jp/posts/short-ahc-llm-rules-en>）。基准接近纯人类。
- AHC072：旧规则（20250616 版）允许用 AI，但禁止让 AI 根据运行结果自动反复改进（题目页原文）。
- AHC074：首次分部门（<https://atcoder.jp/posts/long-ahc-divisions-2026>）。`results/json` 里 Division 1 = Human Only（第一名 noimi），Division 2 = With AI（第一名 mech_39），由编辑页的用户解说标注核对。With AI 部门前十名按规则要在赛后一周内公开 AI 用法（模型、harness、提示词），编辑页已有 10 篇。

## 2. 官方工具和授权

**工具包**：每场题目页都有本地工具 zip（`https://img.atcoder.jp/ahc07X/<id>.zip`）和 Windows 预编译版。五场的 zip 内容相同结构：

```
tools/Cargo.toml  Cargo.lock  README.md  README.html  seeds.txt (0..99)
tools/src/lib.rs  src/vis.rs  src/bin/gen.rs  src/bin/vis.rs  (074 另有 src/bin/tester.rs)
tools/in/0000.txt .. 0099.txt   (种子 0 到 99 的输入)
```

- 依赖全部锁定版本：rand 0.9.2、rand_chacha 0.9.0、rand_distr 0.5.1、itertools 0.14.0、proconio 0.5.0、svg 0.18、clap 4.6（Cargo.lock 46 个包），edition 2024，需 Rust 1.85 以上。没有 build.rs。
- `gen seeds.txt [-d dir] [-v]`：按种子生成输入，`-v` 输出每个输入的特征 CSV（N、K、M 等）。072 的生成器还能固定参数（`--fix-n` 等），方便按参数分组测试。
- `vis in out`：打印 `Score = X` 并输出 SVG/HTML 可视化。074 的 `tester cmd < in > out`：运行选手程序做交互，把分数打到 stderr。**测试器不限时**，时限要由我们的评分脚本自己加。
- **泄题检查**：`lib.rs` 的公开函数只有 parse_input、generate、parse_output、score/evaluate、verdict 及可视化相关；全文搜 solve、greedy、annealing、beam 无结果。工具包不含任何解法。README 只讲用法。

**授权**

- 工具包里**没有 LICENSE 文件**，题目页也没写授权。
- AtCoder 使用条款（<https://atcoder.jp/tos?lang=en>，"Intellectual Property Rights"）：构成服务的文字、图片、程序、数据等的全部权利（所有权、知识产权等）属于 AtCoder 或相应权利人，用户自己创作的除外。没有给出任何再利用许可。禁止事项是概括性的（"可能对服务或本公司造成损害的行为""本公司认为不当的其他行为"），没有专门针对抓取或基准使用的条款。
- AtCoder Datasets（<https://datasets.atcoder.jp/>）：官方数据授权业务，"for companies only and requires a minimum purchase of $100,000"，明确列出"Heuristic (AHC) data: Optimization contests with scored solutions and standings"。说明 AtCoder 把这类数据当作可授权的商品。
- ALE-Bench 的做法：数据集 <https://huggingface.co/datasets/SakanaAI/ALE-Bench> 声明 "officially provided by AtCoder Inc."，授权 CC BY-ND 4.0（不允许演绎）；代码 <https://github.com/SakanaAI/ALE-Bench> 为 Apache-2.0；论文（<https://arxiv.org/abs/2506.09050>）写明 "ALE-Bench is co-developed with AtCoder, which guarantees that all data are fully licensed"。数据集只到 2025 年的 40 道题，不含我们的五场。
- 结论：内部跑基准、不再分发，风险低；**不要把题面、工具、生成的输入、逐点人类数据放进公开仓库**。BENCHMARK.md 里只写题号、官方链接和我们自己的分数。逐点人类数据含选手用户名，也只留在本地。如果以后想公开题目包，先写信给 AtCoder。

## 3. 人类基准

**公开能拿到的**

| 数据 | 地址 | 登录 | 071 | 072 | 073 | 074 | 075 |
|---|---|---|---|---|---|---|---|
| 名次和 performance（每人） | `/contests/ahc07X/results/json` | 否 | 有 | 有 | 有 | 有（分部门） | 有 |
| 总分榜（每人总分） | `/contests/ahc07X/standings/json` | **是**（302 跳登录页） | 需登录 | 需登录 | 需登录 | 需登录 | 需登录 |
| 系统测试种子 | `img.atcoder.jp/ahc07X/seeds.txt` | 否 | 无（短期赛不公开） | 有，sha256 与题面一致 | 无 | 有，sha256 与题面一致 | 无 |
| 逐点原始分（每人每点） | `img.atcoder.jp/ahc_standings/ahc07X/result.csv` 和 `input.csv` | 否 | 403 | **有**（1056 人 × 2000 点） | 403 | 403（暂无） | 403 |

`ahc_standings` 是 AtCoder 官方的"Detailed Standings"查看器（AHC072 编辑页有链接 <https://img.atcoder.jp/ahc_standings/index.html?contest=ahc072>）。`result.csv` 首行是计分类型（`min`、`max`、`rank_min`、`rank_max`、`raw`）和基数 1e9，之后每行一个选手、2000 个原始分（负数表示该点失败）；页面本身就支持 `&add=` 参数把额外的一行成绩插进排名，正好是我们要做的事。clist.by 对我们返回 403。

**怎么估名次**

- **AHC072（精确）**：在官方 2000 个系统测试输入上跑选手程序，把它的 2000 个原始分作为新的一行插入，按 MIN/YOUR 重算所有人的相对分并排名（插入新成绩会改变某些点的 MIN，所以必须整体重算）。实测：用 `result.csv` 重算出的名次和官方 `results/json` 的名次，前 300 名里 299 人一致（误差不超过 1，另 1 人不在 json 里）。名次再用 `results/json` 的"名次到 performance"表线性插值得 performance（ALE-Bench 同法）。
- **AHC074**：同上，用 `rank_min` 规则在 Human Only 部门（或 With AI 部门）内部重算。逐点数据目前 403；072 的数据是在编辑页发布的，074 可能稍后公开，建议正式抽题前再查一次 `https://img.atcoder.jp/ahc_standings/ahc074/result.csv`。没有这份数据就无法给人类名次，因为按名次计分必须知道每个点上每个人的分数。
- **短期赛（071、073、075）**：赛时 150 个测试点的种子不公开，但分数是绝对分求和，可以这样估：用一组我们自己生成、选手没见过的新种子（建议 1000 个）跑选手程序，取每点平均分 × 150 作为"估计比赛总分"，放进人类总分榜得到名次，再插值得 performance。需要人类总分榜，只能登录后取 `standings/json`（每场一个请求）。
- **这样估的误差（用 072 真实数据模拟）**：把 072 当作绝对分题（取全部点都成功的 858 人），随机取 150 个点当"人类的隐藏测试集"，另取 K 个点当"我们的新种子"，看估出的名次和真实名次差多少（`F:\mutu-bench-data\build\R\scripts\sim_abs.py`，40 次重复）：

  ```
  K=150 : 名次误差 90% 分位 24 到 97 名（共 858 人）
  K=500 : 19 到 82 名
  K=1000: 16 到 85 名；中位误差 -2 到 +14 名
  ```

  误差主要来自人类那 150 个点本身的抽样，增大 K 只能部分减小。072 的绝对分是重尾的（N、K、M 都在变，还有 100000·E 惩罚），所以这是偏悲观的上界；071、073、075 的规模参数固定，单点分数波动小得多。**关键是这个误差对所有组一样**（各组用同一批新种子评分），只影响"相当于人类第几名"这个锚点，不影响组间比较。报告里给 performance 时附区间。

- 相对分题如果只用新种子而没有人类逐点数据，就无法估名次；072 用官方种子正好避开了这个问题。另外模拟中真名次 10、100、300、600 的选手，只用 150 个官方点重算相对分，名次波动只有几名（例如 100 名落在 93 到 104），说明相对分排名本身很稳。

**ALE-Bench 的代码能否复用**：`src/ale_bench/data.py` 里的 `RelativeResults.recalculate_relative_score`（支持 max、min、rank_max、rank_min）和 `RankPerformanceMap.get_performance`（名次到 performance 的插值）正是我们要的逻辑，Apache-2.0，可以复用（保留版权声明和许可）。它的数据集（CC BY-ND）不含我们的五场，用不上。

## 4. 离线可行性（实测）

环境：本机 Docker 29.2.1，虚拟机 12 核 16 GB。镜像 `rust:1.99.1-slim-bookworm`（2026-11-05 发布）加 apt 的 g++ 和 python3。注意：Docker 配置的国内镜像源（hub-mirror.c.163.com）BuildKit 拉不到，先 `docker pull` 一次（守护进程会回落到官方源）再 build 就行。五场一起做了。

**Dockerfile**（构建上下文 `F:\mutu-bench-data\build\R\docker\`，`tools/ahc07X` 是解压出的工具包，删掉了 in/ 目录）：

```dockerfile
FROM rust:1.99.1-slim-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends g++ python3 time && rm -rf /var/lib/apt/lists/*
ENV CARGO_HOME=/opt/cargo
COPY tools /opt/ahc
# 只有这一步联网：按 Cargo.lock 把 crate 取到 CARGO_HOME
RUN for c in /opt/ahc/*; do (cd $c && cargo fetch --locked) || exit 1; done
ENV CARGO_NET_OFFLINE=true
COPY sol /opt/sol
COPY run.sh /opt/run.sh
```

```
$ docker pull -q rust:1.99.1-slim-bookworm
$ time docker build -q -t mutu-bench/r-feas:tmp .
real 1m8.169s
$ docker images   ->  mutu-bench/r-feas:tmp 1.48GB（基础镜像 1.25GB）
```

`run.sh <contest> 100` 在容器里做：离线 `cargo build --release --offline --locked`（计时）；生成种子 10^12 到 10^12+99（不在 0 到 99 的样例里）；`gen` 生成 100 个输入；编译 C++ 平凡解（`g++ -O2 -std=gnu++20`），C++ 和 Python 各跑 100 个点并用 `vis`（074 用 `tester`）取分。平凡解：071 每列从地面堆 1 宽砖到最高的洞；072 什么都不做；073 只走路；074 纸 = 前 192 个条形码、从不操作；075 k = 1、全部为 1。

```
$ docker run --rm --network none --cpus 1 --memory 2g mutu-bench/r-feas:tmp bash -c "... ; bash /opt/run.sh ahc071 100"
DNS: no resolution
### ahc071 interactive=0
build_seconds 75.3
gen_files 100 gen_seconds 0.02
cpp tests=100 sum_score=493750 zero_scores=0 wall_seconds=15.16 per_test_ms=151.6 max_test_ms=2299
py  tests=100 sum_score=493750 zero_scores=0 wall_seconds=18.05 per_test_ms=180.5 max_test_ms=2386

$ docker run --rm --network none --cpus 1 --memory 2g mutu-bench/r-feas:tmp bash -c "<urllib 探测>; for c in ahc073 ahc075 ahc074 ahc072; do bash /opt/run.sh $c 100; done"
NET: blocked URLError            （访问 https://index.crates.io 失败）
### ahc073 interactive=0
build_seconds 157.9
cpp tests=100 sum_score=15100 zero_scores=0 wall_seconds=2.68 per_test_ms=26.8 max_test_ms=61
py  tests=100 sum_score=15100 zero_scores=0 wall_seconds=8.14 per_test_ms=81.4 max_test_ms=1354
### ahc075 interactive=0
build_seconds 89.9
cpp tests=100 sum_score=154319 zero_scores=1 wall_seconds=2.45 per_test_ms=24.5 max_test_ms=43
py  tests=100 sum_score=154319 zero_scores=1 wall_seconds=5.64 per_test_ms=56.4 max_test_ms=244
### ahc074 interactive=1
build_seconds 81.2
cpp tests=100 sum_score=39163392 zero_scores=0 wall_seconds=7.28 per_test_ms=72.8 max_test_ms=144
py  tests=100 sum_score=39163392 zero_scores=0 wall_seconds=10.95 per_test_ms=109.5 max_test_ms=238
### ahc072 interactive=0
build_seconds 71.4
cpp tests=100 sum_score=814800000 zero_scores=0 wall_seconds=3.5 per_test_ms=35.0 max_test_ms=583
py  tests=100 sum_score=814800000 zero_scores=0 wall_seconds=4.35 per_test_ms=43.5 max_test_ms=75
```

完整输出在 `F:\mutu-bench-data\build\R\logs_ahc071.txt` 和 `logs_rest.txt`。分数合理性：073 平凡解每点 151 = M + 1；072 每点 100000·M；C++ 和 Python 分数完全一致；075 有一个点得 0 是合法分数（S 极大时公式本身给 0），不是出错。

**官方系统测试输入可复现**：

```
$ docker run --rm --network none --cpus 1 -v F:/.../dl/ahc072:/seeds:ro mutu-bench/r-feas:tmp \
    bash -c "cd /opt/ahc/ahc072 && cargo build --release --offline --locked -q; ./target/release/gen -v /seeds/seeds.txt --dir /tmp/in"
rows matching official input.csv features: 2000 / 2000
```

**汇总（单核）**

| 项目 | 实测 |
|---|---|
| 镜像构建（apt + 五场 crate 预取） | 68 s，1.48 GB（基础 1.25 GB） |
| 离线编译一场的工具（release） | 71 到 158 s |
| 生成 100 个输入 | 0.02 到 0.06 s |
| 每测试点（平凡解 + 评分） | C++ 25 到 152 ms，Python 44 到 181 ms（071 的 vis 要画 SVG，最慢） |
| 真实解法的评分耗时（推算） | 选手会用满 2 s 时限：150 点约 5 分钟，1000 点约 34 分钟，2000 点约 67 分钟（单核串行）；4 核并行约四分之一 |

正式搭题时工具应在镜像里预编译好，智能体开局就能用。`--cpus 1` 只是 CFS 配额，容器里 `nproc` 仍是 12；评分时应改用 `--cpuset-cpus` 固定核，并用 `timeout` 加 CPU 时间限制每个点 2 s（测试器不管时限）。本机 CPU 和 AtCoder 评测机速度不同，正式前要用一个固定程序校准时限（ALE-Bench 为此推荐固定的 AWS c6i 机型）。

清理：`mutu-bench/r-feas:tmp`（1.48 GB）和拉下来的 `rust:1.99.1-slim-bookworm`（1.25 GB）都已删除；`F:\mutu-bench-data\build\R\` 共 20 MB 保留。

## 5. 同窗口的其他开放式优化比赛（只做了浅查）

- **Kaggle Santa 2026 "The Elf Calculator"**（<https://www.kaggle.com/competitions/santa-2026>）：2026-11-05 开始，截止 2027-01-28；用尽量少的指令写出构造大数的算术程序，1000 道小题，总指令数越少越好。数据和评分规则公开，社区有公开的精确校验器；排行榜赛后才是最终的。规模是几个月的长赛，不适合 4 h，可作后备。
- **Topcoder Marathon Match 167（09-23 至 09-30）、168（11-04 至 11-11）**：日期只来自第三方列表（<https://internshala.com/competitions/topcoder-marathon-match-tournament-2026-dates-eligibility/>），未在 Topcoder 官网核实。Topcoder MM 通常提供 Java 本地测试器，最终榜单公开；授权情况未查。
- **其他**：Codeforces 上没找到窗口内的启发式比赛；ICFP Contest、AWTF 都在窗口之前。

## 6. R 赛道的题目格式（建议）

**题量**：4 题（071、072、073、075），074 在逐点数据公开后作为第 5 题；数据不公开也可以加，只做组间比较，不给人类名次。

**时限**：每题 4 h（和短期赛相同）。长期题（072、074）人类有 10 天，智能体也只给 4 h：这样对组间比较完全公平，只是"相当于人类第几名"要写明是"4 h 对 10 天"，不能和短期题的名次直接比。

**资源**：智能体容器沿用 6 核 7 GB（可以并行跑本地测试）；最终评分每个点单线程、固定核、2 s。

**智能体看到的东西**（各组完全相同）：

- `prompt.md`：英文题面转 Markdown（含 Story、Scoring、输入输出格式、Input Generation 段落；073、074 的示意图 svg/gif 作为文件附上）。删掉比赛专用内容：提交间隔、系统测试说明、AI 使用规则、网页可视化链接。加上我们的规则：时限 4 h、只交一个文件 `/work/solution.cpp`（g++ -O2 -std=gnu++20）或 `/work/solution.py`、按到时那一刻的文件评分、每点 2 s 时限、评分用的是没见过的新输入（短期题）或另一批输入（长期题）、按什么方式计分（短期题说明我们对失败的点单独记 0，见下）。
- `/opt/tools`：预编译好的 gen、vis（074 还有 tester）以及源码（源码含评分函数，人类选手也有）；`in/` 里种子 0 到 99 的输入。
- 一个统一的本地评测脚本 `score.sh <seed范围>`：按 2 s 时限跑解法、调 vis/tester 取分，输出每点分数和平均分。这同时是 `publicTest`，也是 ④ 从 N 份里挑一份的依据。

**隐藏评分**：

| 题 | 评分输入 | 计分 | 人类锚点 |
|---|---|---|---|
| 071、073、075 | 1000 个新种子（由一个只存在 hidden/ 里的随机种子派生，智能体看不到） | 每点绝对分；失败的点记 0，取平均 × 150 | 登录取的总分榜，名次插值成 performance |
| 072 | 官方 2000 个系统测试种子（不放进镜像） | 插入官方逐点数据重算 MIN/YOUR | 精确名次和 performance |
| 074 | 官方 2000 个系统测试种子 | 在 Human Only 部门里重算 rank score | 逐点数据公开后才有 |

短期赛原规则是"任何一个点失败整份 0 分"。人类赛中能看到 150 个点的结果并修正，我们的智能体只能靠本地测试，照搬会让一个罕见边界错误直接清零、方差极大。建议主指标按点记 0，"严格规则"作为辅助指标同时报告，题面里写明。

**主指标**：每题的**估计 performance**（AtCoder 的 Elo 式分数，跨题可比，没有硬上限，ALE-Bench 同用）。同时报告人类百分位（名次 / rated 人数）和归一化分数（我方得分相对人类第一名）。074 在人类数据缺失时改用"所有组所有运行合并后按 AHC 规则算的相对分"（组间比较仍然有效）。另外每小时对快照在 150 个点上评一次，画"分数随时间"曲线（复用 5 分钟快照，只是评分频率降低）。

**统计**：开放式优化每次运行波动很大，只有 4 到 5 题时，单靠题目配对没有检验力（5 题的符号检验双侧最小 p = 0.0625）。所以**每题每组至少重复 3 次**。分析：题内配对，以运行为单位做分层置换检验（每题内打乱组别标签，4 题 × 每组 3 次已有足够多的排列），加上按题和运行分层的 bootstrap 置信区间；或用混合模型 performance ~ 组 + (1|题)。结论门槛建议沿用第 5 节思路，比如 ③ 比 ④ 平均高出至少 100 performance 且 p < 0.05（数值请你定）。

**④ 的选择**：N 份各自用 `score.sh` 在公开种子 0 到 99 上的平均分挑最好的一份，完全不碰隐藏输入。和 A/B 赛道不同，这里公开测试能真实反映质量，所以 ④ 在 R 赛道会比较强，这本身就是有意义的对照。

**花费（粗估，未实测）**：开放式题目没有"做完"的时刻，只要提示里说"用满 4 h 持续改进"，智能体会一直工作。参照试点（简单题 ① 平均 $0.59、③ $1.49）和美术测试（单模型约 $20、协作约 $74），估计 4 h 一次：① 约 $15 到 40（Claude 等价费用），② 量级相近，③ 约为 ① 的 2.5 到 4 倍，⑤ 约 1.5 到 2 倍，④ 为 N 倍 ①。每题每轮五组合计约 $120 到 300。墙钟：①② 并行 4 h，③、⑤ 各 4 h，④ N 份按机器每次只能并行 2 个算，N = 3 约 6 h，合计每题每轮约 18 h；4 题 × 3 轮约 9 天连续运行，实际受额度窗口限制会更长。建议先用 1 题每组 1 次做试点，测出真实花费再定轮数。

**泄题风险**：

- 工具包不含解法（见第 2 节）。
- 赛后公开的有：官方编辑（071 有出题人解法 writer_solution，072、073、074 有编辑和讲解，075 有 PDF）、选手解说、074 With AI 部门前十名公开的提示词和 AI 用法。智能体离线看不到；两边模型知识截止 2026 年 6 月，早于所有五场。
- 072、074 的系统测试种子公开在网上，但只放在 hidden/，镜像里只有种子 0 到 99 的输入。
- 依赖的 crate 都是通用库，不含题目相关内容。

## 7. 需要编排方决定的事

1. **短期赛人类总分榜要登录**。要给 071、073、075 人类名次，需要一个 AtCoder 账号的会话去取 `standings/json`（每场一个请求，只存本地，不公开）。不取的话这三题只能做组间比较。是否用你的账号？
2. **074 是否加入**：现在加入就只做组间比较；或者等官方逐点数据（定期查 `ahc_standings/ahc074/result.csv`）。
3. **智能体提前停下怎么办**：开放式题目上 Claude Code 和 Codex 往往做出一个像样的解就结束，远不到 4 h。AtCoder 自己的观察是"只要反复说'继续'，AI 就能发挥出足够的性能"。选项：(a) 不干预，停下就按当时的文件评分（测的是"自己会不会持续研究"）；(b) 提前结束时由测试架用固定文字续跑（"还剩 X 分钟，继续改进"），直到时间用完，各组同一规则。我倾向 (b)，否则 4 h 的时限对单模型组形同虚设，比较的主要是"谁停得晚"。
4. **MutuCode 模板**：现有 ③ 模板（辩论、实现加复现、评审、最多返工 2 轮）是为"对或错"的题设计的，跑完一遍就结束，不会循环优化 4 h。R 赛道要不要单独冻结一个模板（例如评审节点的检查命令改成 `score.sh`，返工条件改成"分数没提高"），以及这和"所有题同一模板"的原则怎么协调。
5. **重复次数和预算**：每题每组 3 次是统计上的下限，墙钟约 9 天以上。是否接受，或者先试点再定。
6. **结论门槛**：performance 差多少算"明显更好"（我建议 100）。
7. **公开范围**：确认 R 赛道的题面、工具、输入和人类逐点数据都只留在本地，公开报告只给链接和我们的分数。

## 文件

- 下载的原始数据（不可信，未执行）：`F:\mutu-bench-data\build\R\dl\`（五场工具包、072/074 种子）、`F:\mutu-bench-data\build\R\web\`（题目页、results json、072 逐点数据 `st/ahc072/`、ALE-Bench README 和 data.py）。
- 我写的脚本：`F:\mutu-bench-data\build\R\scripts\`（`h2t.py` 题面转文本，`ana072.py` 名次重算和抽样稳定性，`sim_abs.py` 绝对分估名次误差模拟）、`F:\mutu-bench-data\build\R\docker\`（Dockerfile、run.sh、平凡解 sol/）。
- 日志：`F:\mutu-bench-data\build\R\logs_ahc071.txt`、`logs_rest.txt`、`gen072_features.csv`。
