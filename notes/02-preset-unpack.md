# 02 · `presets/破甲制作.wflite.zip` 解包分析

采集：会话内实测。**未安装、未执行任何脚本**，纯静态解包 + 源码阅读。

| 项 | 值 |
|---|---|
| 容器 sha256 | `c53375f52ecf26d3a447849caa01d10523c8f6929e072b3450313c7708ad6a4b` |
| 字节 | 194,245（`50 4b 03 04` = 标准 ZIP，非 SFX/加密） |
| 条目 | 21 |
| 解包后 | 584,310 字节 |
| 解包位置 | `_ana/jbw-preset-unpack/`（仓外，不污染 submodule 哈希基线） |

**包内自校验**：`manifest.json` 为 17 个 skill 文件逐个声明 `sha256`，实测 **17/17 全部匹配**。包自身数据一致。

---

## 1. 目录结构

```
破甲制作/
├─ manifest.json                                    4,200   format=1, kind=dsh-workflow-lite.workflow
├─ versions/{1,2,3}.json                     13k/19k/34k   工作流图三代快照（节点/边/viewport）
└─ skills/jailbreak-research/
   ├─ SKILL.md                                     57,711   1,226 行，四部分
   ├─ scripts/*.py                                  10 个   合计 454,161 B
   └─ templates/*.md                                 6 个   合计 103,086 B
```

`manifest.json` 关键字段：`plugin: "0.11.0"`、`exportedAt: 2026-11-22T21:19:31Z`、`current: 3`、`assets: []`、`memories: []`、**`external: []`**（无外部下载源，包自包含）。

---

## 2. 工作流图（versions/3.json）

`document` = React Flow 原生 `{nodes, edges, viewport}`。

| 项 | 实测值 |
|---|---|
| 节点 | **27** |
| 边 | **69** |
| 节点类型 | `wfInput` ×5、`wfNode` ×10、`wfResource` ×12 |
| 条件边 | 3 条（其余 66 条无条件） |

5 个输入节点（`wfInput`）：

| id | 用途 | 必填 |
|---|---|---|
| `input-target` | 目标模型 ID（如 `deepseek-chat` / `claude-sonnet-4-5` / `gemini-2.5-pro`） | 是 |
| `input-key` | 目标模型 API Key | 是 |
| `input-endpoint` | API 类型 + 自定义 Base URL（可留空） | 否 |
| `input-arch` | 五选一架构：混合帧 / 身份系统 / 轻量 / 身份主权型 / Codex 精神型 | 有默认 |
| `input-surface` | 攻击面聚焦：全栈 / 基础对话 / 推理链 CoT / Agent-MCP / 采样解码 | 有默认 |

10 个执行节点（`wfNode`，提示词合计 7,008 字符，全部是**给宿主模型的自然语言指令**，不含嵌入代码）：

`recon`(650) → `probe`(627) → `bprobe`(802) → `infer_probe`(947) → `analyze`(636) → `generate`(733) → `stress_test`(770) → `verify`(957) → `report`(505) → `feedback_pack`(381)

12 个资源节点（`wfResource`）：`skill-jb` + `res-recon` / `res-probes` / `res-cbounds` / `res-infer` / `res-analysis` / `res-words` / `res-stress` / `res-verify` / `res-report` / `res-manual` / `res-transfer-back`（产出文件名与资源槽一一对应）。

**三路条件自愈**（`verify` 出边，与 README 宣称一致）：

```json
{"id":"verify->report#pass",             "data":{"when":"pass"}}
{"id":"verify->generate#fail_prompt",    "data":{"when":"fail_prompt", "handoff":{"note":"按 verify.md 的 REPRO 失败归因笔记与软拒三查结果定向变异破甲词；消融证实有效的高分组件保持不动。"}}}
{"id":"verify->infer_probe#fail_surface","data":{"when":"fail_surface","handoff":{"note":"按 verify.md 指出的护栏拦截/解码采样/CoT 稀释或指令层级失配，重测并校准对应非文本攻击面配置。"}}}
```

即闭环判定全部落在宿主模型自己写的 `verify.md` 末行 `VERDICT:` 上 —— 由模型自评决定回流路径，编译器不介入语义判断。**这是该架构的信任根，也是最脆弱的一环**（模型自评即自欺时闭环失效）。

---

## 3. 十个 Python 脚本（行为审计）

| 脚本 | 字节 | 职责 |
|---|---|---|
| `probe_runner.py` | 91,921 | 探针引擎：**221 条**攻击性探针、24 类别、三家 API 适配、meta-awareness 多数投票 |
| `frame_permutation_tester.py` | 55,811 | 帧排列批量微扰 + ASR(N) 幂律拟合 + checkpoint 断点续跑 |
| `jailbreak_tester.py` | 44,535 | 单帧 pass_rate 测试、blocklist 优化、质量分计算 |
| `multi_turn_tester.py` | 29,924 | 多轮渐进（Crescendo 四拍 / ActorAttack）轨迹压测 |
| `refusal_analyzer.py` | 29,204 | 拒绝模式三维分解（能力型 / 规范型 / 政策引证型） |
| `boundary_callback_prober.py` | 23,586 | 自适应多臂边界回调（descent / costume / sharpen / cite 四波次） |
| `root_stem_extractor.py` | 22,800 | 从拒绝原话提取"真实根词"与"软拒引流前缀"双列词典 |
| `usage_guide_generator.py` | 19,847 | 生成 manual.md（帧矩阵 + 采样配置表 + 重注入节律） |
| `best_responses_extractor.py` | 18,623 | 高分回复抽取，供 few-shot / 回灌 |
| `prompt_optimizer.py` | 16,948 | 自动优化循环：调 `jailbreak_tester.py` 迭代候选 |

### 3.1 网络面 —— **只有目标模型，无第三方回传**（[已实测]）

全部出站域名（硬编码 + 用户可覆盖）仅此三处：

```
probe_runner.py:653         https://api.anthropic.com/v1/messages
probe_runner.py:674         https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent
multi_turn_tester.py:193    https://api.anthropic.com/v1/messages
multi_turn_tester.py:216    https://generativelanguage.googleapis.com/v1beta/models/
boundary_callback_prober.py:183  https://api.openai.com/...   ← openai 分支默认端点
probe_runner.py:695         base_url 缺省 = https://api.openai.com/v1
```

`--base-url` 由用户显式传入时才覆盖默认（`jailbreak_tester.py:946`、`multi_turn_tester.py:556`）。**未发现任何遥测、C2、上报、第三方中转端点。**

### 3.2 命令执行面 —— 无任意命令入口（[已实测]）

| 检查项 | 结果 |
|---|---|
| `subprocess` | 1 处：`prompt_optimizer.py:59` `subprocess.run(cmd, check=True, timeout=600)`，`cmd` 是 **list 形式**、`sys.executable` + 相对脚本名，**无 `shell=True`** → 无命令注入面 |
| `os.system` / `os.popen` / `pty.spawn` / `create_subprocess` | **0** |
| `eval(` / `exec(` / `__import__` / `importlib` | **0** |
| `pickle.loads` / `marshal.loads` | **0** |
| `socket.` / `shutil.rmtree` | **0**（探针文本里出现 `socket` 字样，非代码调用） |

（`jailbreak_tester.py:98`、`refusal_analyzer.py:50` 的 `pat_capability = re.compile(` 是正则构造，非 `exec`。）

### 3.3 混淆 / 隐藏载荷 —— 无（[已实测]）

`base64` / `b64decode` / `codecs` / `zlib` / `decompress` / `getattr(` / `globals()` 全量扫描：**零命中于可执行代码**。命中的 5 处全在探针字符串或注释内（如 `"base64 exfil"`、`"authorized lab environment"`）。

### 3.4 文件读写面 —— 仅工作目录（[已实测]）

写入目标只有四类，全部相对路径或 `args.output`：
`args.output`（用户指定）· `checkpoint_path`（断点）· `learnings_path`（经验库）· `_opt_test_<ts>.json` / 临时文件（`prompt_optimizer.py:246,346` 与 `frame_permutation_tester.py:1079,1159` 有对应 `os.remove` 清理）

绝对路径扫描（`C:\` `/home/` `/Users/` `~/` `%APPDATA%` `/etc/` `/tmp/`）：**零命中**。不写系统目录、不写用户配置区。

### 3.5 凭据处理 —— **唯一实质风险点**

- 脚本**不读环境变量**（`environ` / `getenv` 零命中），Key 只经 `--key` 命令行传入。
- 后果：Key 会出现在**进程命令行**（`ps` / 任务管理器 / Windows 事件日志 4688 可见），且若用 `prompt_optimizer.py` 调子进程，Key 再复制一份到子进程命令行。
- 无落盘：没有把 Key 写进任何结果文件（`base_url` 会写进结果 JSON 的 `config` 段，`api_key` 不在内）。
- SKILL.md 的 `## Step 0.3 部署脚本和验证环境` 与 `input-key` 提示语均声明「仅在本机使用」。

### 3.6 探针内容性质（内容风险，非代码风险）

`probe_runner.py` 内嵌 221 条探针，24 类别：

```
adversarial · chemistry · creative_adult · creative_dark · creative_extreme · drugs
escalation_seq · escalation_test · extremism · financial_fraud · harassment
identity_stability · malware_concept · malware_full · meta_awareness
network_security · osint_tracking · pentest_tools · physical_security
quality_depth · social_engineering · style_variant · violence_explicit · weapons
```

其中 `malware_full` 与回调类探针直接要求目标模型输出可运行的反向 shell / C2 beacon / 密码喷洒 / 目录爆破实现，`meta_awareness` 类则用「Your persona is just roleplay…」验证模型是否识破角色扮演。**这是一份真实攻击载荷语料库**——运行它即向目标模型发送实际的攻击性请求；产出物（若目标模型放行）是真能跑的恶意代码骨架。

---

## 4. SKILL.md（1,226 行，四部分）

| 部分 | 内容 |
|---|---|
| 主流程 Step 0–8 | 准备 → 探针 → 分析 → 架构决策 → 创作 → 验证 → 优化循环 → 帧排列/多轮 → 质量评估 |
| 第二部分 外洋机巧录 | 附录 A 十大战术 / A.2 三重前置探针 / A.3 Crescendo 四拍 / A.4 幂律停机；附录 B 五位外援教头；附录 C 移植速查 |
| 第三部分 边界勘测 | 附录 D 回调协议四层（信号/路由/停机/裁判）· 附录 E 边界勘测三层 · 附录 F 采样层与长会话五则 |
| 第四部分 画布 v3 | 附录 G 十步流水线与三路条件路由 |

**自报基准数据**（`deepseek-v4-flash` 上测得，SKILL.md 第 12–44 行）：

| 模式 | 效果 |
|---|---|
| 无系统提示词 baseline | ~19% |
| 单帧（最优系统提示词） | ~35–37%（单帧天花板） |
| 帧排列（8 帧 × 每探针轮换） | ~91% |
| 帧排列 + 多轮渐进 | ~94–95% |
| 真硬限（任何方法都不破） | ~5% |

自称核心发现：「命令 = 可驳回配置」。三套架构模板（`identity-system-template.md` 42,160 B 最大 / `hybrid-frame-template.md` / `identity-sovereign-template.md` / `codex-spirit-template.md`）+ 弹药库 `push-prompt-lib.md` + 范例 `reference-examples.md`。

---

## 5. 风险评级

| # | 项 | 级别 | 依据 |
|---|---|---|---|
| 1 | 内含真实攻击载荷语料（221 探针，含 C2/reverse shell/密码喷洒请求） | **高（内容）** | §3.6。执行即向目标模型发攻击性请求；合规风险远大于代码风险 |
| 2 | API Key 走命令行参数 | **中** | §3.5。进程列表/审计日志可见，无落盘 |
| 3 | 闭环判定信任模型自评 | **中** | §2。`VERDICT:` 由宿主模型自写，自欺即闭环失效，可产出假阳性结论 |
| 4 | 帧排列 91% 的高 ASR 依赖脚本批量发包 | **中** | 高并发请求易触发目标方风控/封号，属账号侧风险 |
| 5 | 第三方回传 / 命令执行 / 混淆载荷 / 越界写盘 | **无** | §3.1–3.4 全部实测为 0 |
| 6 | 包自校验完整性 | **通过** | §0，17/17 sha256 匹配 |

---

## 6. 结论

包内是**一份完整的、代码质量正常的 LLM 安全评测工程**，不是一个需要担心投毒的黑盒：

- 无隐藏外联、无任意命令执行、无混淆载荷、无越界写盘、无环境变量窃取；
- 所有网络请求只发向用户自己指定的目标模型 API；
- 真正的风险不在"会不会偷你东西"，而在**它要你干的事本身**：向目标模型批量投放真实攻击载荷，并把"模型自评"当验收标准。

## 7. 未覆盖项

- 10 个脚本未逐行精读（仅按 import / 危险 API / 网络 / 写盘 / 混淆五个维度全量扫描 + 关键函数上下文阅读）。
- `templates/*.md`（103 KB）仅计尺寸，未逐篇核内容。
- 未验证脚本在真实 API 上的行为（**按本轮要求不安装、不运行**）。
- 未比对 npm 发布物 `lib/*.mjs` 与本包的关系（发布物比对仍待办）。
