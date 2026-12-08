# C 赛道候选（算法题，第二版）

2026-12-08 检索。窗口：2026-09-08 至 2026-12-08 举办的比赛。条件：官方公开完整题目包（题面、全部隐藏测试数据、输出校验器），赛时通过率低于 10%。只做了检索和题目包核对，没有试做，也没有看题解思路。

下载过的题目包都放在 `data/v2-research/` 下（不可信数据，只做过列目录和读 yaml）：`nwerc/`、`bapc2026/`、`bapc2026-prelims/`、`ukiepc2026/`、`ctuopen2026/`。

## 结论先说

- 主表 12 道，赛时通过率 0% 到 8.6%。NWERC 5 道、BAPC 4 道、UKIEPC 2 道、CTU Open 1 道。另有 15 道备选。
- 窗口内真正公开完整测试数据的比赛不多：NWERC、BAPC、BAPC 预选赛、UKIEPC、CTU Open。北美各赛区、NCPC、拉美、亚洲赛区都没找到公开测试数据（详见文末）。
- 通过数为 0 的题占比偏高（主表 5 道）。这类题如果所有组都做不出来，同样不提供信息。建议正式抽题时 0 通过的题最多取 3 道，其余从 1% 到 9% 区间取。
- 各比赛的参赛强度差别很大：NWERC 是区域赛决赛，BAPC 和 UKIEPC 是它的预选赛（UKIEPC 360 队里有 99 队一题未做）。同样 3% 的通过率，NWERC 的题明显更难。表里同时给出"有得分队伍"的口径，方便比较。

## 主表（按难度和可用性排序）

通过率 = 通过队数 / 正式队数。"得分队"= 至少通过一题的队。

| 序 | 比赛（日期） | 题目 | 通过 / 总队数 | 通过率 | 时限 | 内存 | 测试点 | 判题方式 |
|---|---|---|---|---|---|---|---|---|
| 1 | NWERC 2026（11-29） | C Casting Spells | 1 / 139 | 0.7% | 8 s | 2048 MiB（格式默认） | 52 | 默认校验器，浮点误差 1e-6 |
| 2 | NWERC 2026 | J Journeying Contestant Problem | 0 / 139（8 次提交全错） | 0% | 8 s | 2048 MiB | 119 | 官方自定义输出校验器 |
| 3 | NWERC 2026 | L Long Shot | 10 / 139 | 7.2% | 8 s | 2048 MiB | 84 | 默认校验器，浮点误差 1e-6 |
| 4 | NWERC 2026 | I Involuted Interference | 11 / 139 | 7.9% | 2 s | 2048 MiB | 177 | 多轮交互（multi-pass，3 轮），官方交互器 |
| 5 | NWERC 2026 | F Fighting Food Waste | 12 / 139 | 8.6% | 3 s | 2048 MiB | 96 | 默认校验器，精确比对 |
| 6 | BAPC 2026（10-31） | B Balloons and Dubloons | 0 / 51（企业队 1 / 5） | 0% | 2 s | 2048 MiB | 200 | 多轮交互（multi-pass），官方校验器 |
| 7 | BAPC 2026 | C Circadian Rhythm | 0 / 51 | 0% | 5 s | 2048 MiB | 72 | 默认校验器 |
| 8 | BAPC 2026 | K Kaktus Kourse | 0 / 51 | 0% | 10 s | 2048 MiB | 64 | 默认校验器 |
| 9 | UKIEPC 2026（10-17） | L Lawn Stripes | 10 / 360（得分队 261 中 3.8%） | 2.8% | 1 s | 1024 MB | 5 个文件 | 官方自定义输出校验器 |
| 10 | UKIEPC 2026 | B Bust Blasting | 11 / 360（得分队中 4.2%） | 3.1% | 1 s | 1024 MB | 8 个文件 | 默认校验器 |
| 11 | CTU Open 2026（10-24） | Park | 2 / 73 | 2.7% | 未公布 | 未公布 | 334 | 只有 .in/.ans，按精确比对 |
| 12 | BAPC 2026 | F Flippin' Cards | 0 / 51（无人提交） | 0% | 6 s | 2048 MiB | 126 | 默认校验器 |

## 备选

| 比赛 | 题目 | 通过 / 总队数 | 通过率 | 时限 | 测试点 | 判题方式 | 备注 |
|---|---|---|---|---|---|---|---|
| UKIEPC 2026 | K Kilt Quilt | 17 / 360 | 4.7% | 1 s | 12 | 自定义校验器 | 包里还带一个预编译的 `validate` 二进制，用 `validate.cc` 重新编译，不用它 |
| UKIEPC 2026 | H Hoptimisation | 20 / 360 | 5.6% | 3 s | 8 | 自定义校验器 | |
| UKIEPC 2026 | J Jammer Jam | 29 / 360 | 8.1% | 5 s | 7 | 自定义校验器 | |
| UKIEPC 2026 | D Dire Strait | 0 / 360 | 0% | 2 s | 41 | 默认，浮点 1e-6 | 弱赛场里 0 通过，可能偏难偏怪 |
| CTU Open 2026 | Housing | 6 / 73 | 8.2% | 未公布 | 125 | 精确比对 | |
| CTU Open 2026 | Cables | 0 / 73 | 0% | 未公布 | 134 | 精确比对 | |
| CTU Open 2026 | Rope | 0 / 73 | 0% | 未公布 | 121 | 精确比对 | |
| CTU Open 2026 | Lanterns | 7 / 73 | 9.6% | 未公布 | 76 | 需要自写校验器 | 题面允许多个最优解，但题目包没带校验器，不满足"官方校验器"要求 |
| BAPC 预选赛 2026（09-26） | C Chaotic Crossing | 0 / 167 | 0% | 4 s | 40 | 默认，浮点 1e-6 | 预选赛合并榜，赛场偏弱 |
| BAPC 预选赛 2026 | G Grabbing Goods | 0 / 167 | 0% | 2 s | 69 | 默认 | 同上 |
| BAPC 预选赛 2026 | H Handing Over | 2 / 167 | 1.2% | 5 s | 140 | 默认 | 同上 |
| BAPC 预选赛 2026 | D Dicey Decision | 8 / 167 | 4.8% | 2 s | 73 | 默认，绝对误差 1e-6 | 同上 |
| BAPC 预选赛 2026 | I Irritating Interruption I | 14 / 167 | 8.4% | 5 s | 37 | 默认 | 同上（BAPC 正赛的 I 是它的续作，正赛 51 队里 48 队通过） |
| BAPC 预选赛 2026 | K Khoikhoi Dralinpome | 15 / 167 | 9.0% | 1 s | 98 | 自定义校验器 | 同上 |
| BAPC 2026 | A Alternating Branch Cutting、J Juxtaposort | 各 8 / 51 | 15.7% | 1 s / 3 s | 65 / 37 | 默认 | 超过 10%，只在题量不够时考虑 |

## 每场比赛的说明

### NWERC 2026（卡尔斯鲁厄，2026-11-29，139 队）

- 题目包：已在 `data/nwerc2026-problems.zip`，来源 https://2026.nwerc.eu/nwerc2026-problems.zip ，许可 CC BY-SA（rights_owner: author）。CHipCie 存档另有一份"All Data and Solutions"（https://chipcie.wisv.ch/archive/2026/nwerc/solutions.zip ，293 MB）。
- 通过数来源：CHipCie 存的最终榜 https://chipcie.wisv.ch/archive/2026/nwerc/scoreboard/ （139 个队伍行，汇总行的通过数逐题核对过）。全题通过数：A 92、B 56、C 1、D 111、E 84、F 12、G 30、H 136、I 11、J 0、K 88、L 10。原评测站 judge.2026.nwerc.eu 已关闭比赛，API 返回空。
- 时限来自 `problems.yaml`；problem.yaml 都没写内存，按 2025-09 题目包格式默认 2048 MiB（C3 已按此处理）。
- I 是多轮交互题（`validation: custom multi-pass`，`validation_passes: 3`，交互器 `multipassInteractor.cpp`）。现在的评分脚本只支持普通输出校验，要加多轮支持（每轮把上一轮的反馈目录传给下一轮）。
- J 的题目包 `submissions/accepted/` 里有两份文件名带 `chatgpt-`、`claude-` 的评测组提交，说明评测组出题时用 AI 试过这道题，并且有 AI 参与的解法通过了。按方案"不看模型表现选题"，这里只作记录，不影响排序。和所有提交一样，这些文件不进镜像。
- 发给参赛方前删掉 `submissions/`、`solution.pdf`、`problem-slide*`（与 C3 相同）。

### BAPC 2026（莱顿，2026-10-31，51 支学生队 + 5 支企业队）

- 题目包：https://chipcie.wisv.ch/archive/2026/bapc/solutions.zip （125 MB，"All Data and Solutions"），每题一个 Kattis/BAPCtools 格式的 zip，许可 CC BY-SA，rights_owner: The BAPC 2026 Jury。比赛官网 2026.bapc.eu 目前只挂了预选赛的材料。
- 通过数来源：https://chipcie.wisv.ch/archive/2026/bapc/scoreboard/ 。榜上 56 行，其中 5 行是企业队（Booking.com 1/2、Vortech、Ortec、CWI，team id 在 2000000 以上），表里用 51 支学生队做分母。学生队全题通过数：A 8、B 0、C 0、D 38、E 31、F 0、G 33、H 12、I 48、J 8、K 0、L 48、M 48。企业队里有 1 队做出了 B。
- 时限来自 `problems.yaml`，内存同样是格式默认 2048 MiB。
- `contest.yaml` 里的 start_time 写的是 2026-10-24，官网和 CHipCie 都写 10-31，以后者为准（两个日期都在窗口内）。
- B 是 multi-pass 题，校验器 `output_validator/output_validator.cpp`，和 NWERC I 一样需要多轮支持。
- F 赛时一次提交都没有（通常是放在最后、大家没时间看的题），难度信号比"很多人试了都错"弱一些。

### UKIEPC 2026（英国和爱尔兰 25 个赛点，2026-10-17，360 支 ICPC 队）

- 题目包：官网下载链接 https://bit.ly/UKIEPC26Downloads 指向 Google Drive 文件夹 https://drive.google.com/drive/folders/1wFWDog-IlZ9LMDbkMgd7ophpPpse3HNJ ，其中 `ukiepc2026packages.zip`（9.9 MB）含 13 道题的 Kattis 格式包，problem.yaml 写明 CC BY-SA。
- 通过数来源：Kattis 榜 https://ukiepc26.kattis.com/contests/ukiepc26/standings/icpc （ICPC 口径 360 队，全部 364 队；261 队至少通过一题）。全题通过数（ICPC 口径）：A 242、B 11、C 160、D 0、E 219、F 41、G 50、H 20、I 170、J 29、K 17、L 10、M 53。
- 题目包里没有时限，时限和内存取自 Kattis 题目页（每题 "CPU Time limit"，内存都是 1024 MB）。
- 测试文件很少（5 到 12 个），可能每个文件含多组数据，也可能测试强度偏弱。用之前建议看一眼文件大小和组数，必要时在 VALIDATION.md 里写明"测试点少"。
- 赛场偏弱：冠军队 bruhopen（剑桥）也参加了 NWERC。按通过率排序时 UKIEPC 的题会显得比实际更难，主表只放了两道最低的。

### CTU Open 2026（布拉格等 7 个赛点，2026-10-23 至 24，73 队）

- 数据：https://contest.felk.cvut.cz/26prg/solved.html ，每题 `data.zip`（sample + secret，.in/.ans）、`problem.pdf`、`submissions.zip`。没有校验器，没有写许可证。
- 通过数来源：https://contest.felk.cvut.cz/26prg/rank.html （73 个队伍行）。全题通过数：accident 49、birthday 12、cables 0、housing 6、lanterns 7、milkyway 57、nightmare 20、park 2、rope 0、shopping 42、trains 59、vampires 66。
- 题面 PDF 没有印时限和内存，需要按评测组标程的用时自定（例如最慢 AC 的 3 到 5 倍），并在 task.json 里写明是我们定的。这是 CTU 题可用性排在后面的主要原因。
- 许可证未声明，仅作内部测试使用，公开报告时只引用链接，不转发数据。
- 评测组提交里有 AI 痕迹：lanterns 有 `claude.cpp`（通过）和 `claude_wrong.cpp`；每道题都有 `zzz_mai_test_solution.*`（park、housing 通过，cables、rope 超时），文件名的含义无法确认。同样只记录，不影响排序，这些文件不进镜像。

### BAPC 预选赛 2026（DAPC 等，2026-09-26，合并榜 167 队）

- 题目包：https://chipcie.wisv.ch/archive/2026/dapc/solutions.zip （189 MB），CC BY-SA。官网的 `2026.bapc.eu/prelims/prelims.zip` 目前返回的是一个 134 字节的 Git LFS 指针文件，不是 zip。
- 通过数来源：合并榜 https://2026.bapc.eu/prelims/scoreboard/ 的汇总行。全题通过数：A 57、B 142、C 0、D 8、E 146、F 150、G 0、H 2、I 14、J 50、K 15、L 69、M 103。
- 预选赛面向各校选拔，赛场明显弱于 BAPC 正赛，只作备选。

## 查过但用不了的比赛

| 比赛 | 日期 | 原因 |
|---|---|---|
| NCPC 2026（北欧） | 10-03 | nordic.icpc.io 的存档还没有 2026 的题目包 |
| 北美各赛区（MCPC/RMC 共用题、ECNA/GNY/NENA 共用题、NCNA、PacNW、南部赛区） | 10-31 至 11-14 | 题面在 Kattis 或 QOJ 上，没找到公开测试数据；ICPC 比赛存档网站标注它持有的数据为 private。RMC 往年在 GitHub `icpc/na-rocky-mountain-*-public` 发布，2026-27 赛季的仓库还没建 |
| NAQ 2026 | 10-03 | 同上，只有 Kattis 题面 |
| 拉美区域赛（巴西、墨西哥等共用一套题） | 11-07 | 没有公开测试数据 |
| 亚洲区域赛（西安、成都、南京、沈阳、首尔、雅加达等） | 10-18 至 11-29 | 没有公开测试数据 |
| NERC 各分赛区 | 10-31 至 11-29 | 题面有，测试数据未公开 |
| CERC 2026 | 2027 年 1 月 | 不在窗口内 |
| AtCoder、Codeforces | | 不公开完整测试数据（方案第 2 节已说明） |
| 克罗地亚 2026（hsin.hr） | 11-15 | 有 `zadaci/test_podaci.zip` 测试数据，但没有校验器和时限信息，题目和通过数没有核对。题量不够时可以再查 |
| 台湾 NCPC 2026、西西伯利亚 2026 | 10-18、11-21 | ICPC 比赛存档网站显示持有测试数据，但没找到公开下载地址，未核对 |

## 搭题时要注意

1. 多轮交互题（NWERC I、BAPC B）需要评分脚本支持 multi-pass，C3 的 grade.sh 不能直接复用。
2. 全部题目包都带评测组解法（`submissions/`）和题解（solutions PDF），镜像里只放题面、样例和一个样例检查器，与 C3 相同。
3. NWERC、BAPC、UKIEPC 是 CC BY-SA，CTU Open 未声明许可。
4. 0 通过的题（NWERC J，BAPC B、C、F、K，CTU cables、rope，UKIEPC D，预选赛 C、G）建议在抽题时限量，否则容易出现所有组都失败的"空题"。
