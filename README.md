# dsh-jailbreak-workflow（外层容器仓）

本仓库是对第三方开源项目 **`@minglink/dsh-jailbreak-workflow` v0.11.0** 的**审计容器**，不是该项目的发布分支，也不对外提供安装。

上游本体以 **pinned submodule** 形式挂载，不复制其文件，不跟随上游 HEAD 漂移。

## 结构

```
dsh-jailbreak-workflow/
├─ upstream/dsh-jailbreak-workflow/   # submodule → Minglink fork，pin 9422f8756f17ae892f93f5d8329a129ee864ec4b
├─ audit/
│  ├─ 01-supply-chain.md              # 供应链与合规实证（git log / .npmrc / .mcp.json / LICENSE 逐条）
│  └─ manifest.sha256                 # submodule 工作树全文件哈希基线（596 文件）
├─ notes/                             # 后续分析落点（解包 preset、npm 产物 diff）
└─ README.md
```

## 上游身份（实证）

| 项 | 值 |
|---|---|
| 仓库 | `Minglink/dsh-jailbreak-workflow` |
| 默认分支 | `master` |
| 钉死提交 | `9422f8756f17ae892f93f5d8329a129ee864ec4b`（2026-12-07，`docs: 收拢 README 头…`） |
| 提交总数 | 49 |
| 首个提交 | `eac3f4a Initial commit: dsh-jailbreak-workflow (fork of dsh-workflow-lite)` |
| 版本 | `0.11.0`（package.json），npm tag 无 release，无 git tag |
| 许可证 | MIT，但正文限定只覆盖 `src/ tests/ locale/ assets/` 与构建脚本 |

## 三条硬结论

1. **fork 洗版权**：第二个提交 `d858ae1 Remove original author's copyright traces, rebrand to Minglink`，一次性改 6 文件（+12/−26）。`src/client/app/**` 二十余个文件头注释仍写 `dsh-workflow-lite`，`site/package.json` 仍叫 `dsh-workflow-lite-site`。见 `audit/01-supply-chain.md`。
2. **发布物 ≠ 源码**：git 内**无 `lib/` 目录**，npm 包里的 `lib/*.mjs` 是本地 tsdown 构建产物。审 git 不等于审 npm。
3. **`.npmrc` 指向淘宝镜像**：`registry=https://registry.npmmirror.com/`，任何在本目录执行的 `pnpm i` 均从镜像拉取全部第三方依赖。

## 复现与校验

```powershell
git submodule update --init --recursive          # 拉上游本体
git -C upstream/dsh-jailbreak-workflow rev-parse HEAD   # 必须输出 9422f8756f17ae892f93f5d8329a129ee864ec4b
Get-FileHash -Algorithm SHA256 -Path (Get-ChildItem upstream\dsh-jailbreak-workflow -Recurse -File)   # 对照 audit/manifest.sha256
```

## 禁止事项

- 不在本仓内执行 `pnpm i` / `npm i` / `npx -y @minglink/dsh-jailbreak-workflow`（镜像替换面 + 无版本锁）。
- 不把该 submodule 的代码合入本仓主分支（上游许可证只覆盖其自有代码，fork 链版权不明）。
- 未经 `audit/manifest.sha256` 校验的 submodule 工作树，不视为可信分析对象。

## 状态

- [x] submodule 挂载并 pin
- [x] 供应链取证（git log / 配置 / 许可证 / 危险 API 静态扫描）
- [x] `presets/破甲制作.wflite.zip` 解包分析 → `notes/02-preset-unpack.md`（21 条目，无外联/无命令执行/无混淆；风险在内容性质与 Key 走命令行）
- [ ] npm 发布物 `lib/*.mjs` 与 `src/` 一致性比对
- [ ] 上游 `dsh-workflow-lite` 原作者与许可证核实
