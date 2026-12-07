# 01 · 供应链与合规实证

采集时间：会话内实测，上游 pin `9422f87`。
方法：`git log` / 文件原文读取 / `Select-String` 全量静态扫描。全部结论标注证据等级。

---

## 1. 版权链：fork 后抹除原作者痕迹（[已实测]）

```
$ git log --pretty='%h|%ad|%an|%s' --date=short   # 49 条，尾部两条：
eac3f4a|2026-11-01|MinLinking|Initial commit: dsh-jailbreak-workflow (fork of dsh-workflow-lite)
d858ae1|2026-11-01|MinLinking|Remove original author's copyright traces, rebrand to Minglink

$ git show --stat --oneline d858ae1
 CHANGELOG.md          | 4 ++--
 LICENSE               | 2 +-
 README.en.md          | 9 +--------
 README.md             | 9 +--------
 package.json          | 8 ++++----
 site/astro.config.mjs | 6 +++---
 6 files changed, 12 insertions(+), 26 deletions(-)
```

作者名在 `2026-11-11` 由 `MinLinking` 改为 `Minglink`（提交 `0b4a897` 起）。

**残留的上游标识**（改品牌未改内部命名）：

| 位置 | 残留 |
|---|---|
| `src/client/app/addStep.ts` `cardFacts.ts` `desktop.ts` `displayLook.ts` `host.ts` `memories.ts` `packTransfer.ts` `reveal.ts` `sessions.ts` `theme.ts` `useArrival.ts` `useBrowse.ts` `useDisplayStats.ts` `useMemoryPick.ts` `useMemoryVersions.ts` `usePluginConfig.ts` `useRunFile.ts` `useRunGraph.ts` `useRunHistory.ts` `useRunLines.ts` `useRuns.ts` | 文件头注释 `* dsh-workflow-lite — …` |
| `site/package.json` | `"name": "dsh-workflow-lite-site"` |
| `plugins/antigravity/rules/AGENTS.md` | 通篇 `workflow-lite` |
| `plugins/antigravity/skills/jailbreak-workflow/SKILL.md` | `workflow-lite` |
| `site/src/content/docs/**` | 存储路径与术语仍用 `.workflow-lite` |

**许可证缺口**（LICENSE 原文，[已实测]）：

```
MIT License
Copyright (c) 2026 Minglink
本许可证只覆盖本仓库自己的代码（`src/`、`tests/`、`locale/`、`assets/` 与构建脚本）。
发布物 `lib/client.js` 里内联的第三方代码另有其许可证，逐条见 `THIRD_PARTY_NOTICES.md`。
```

即 MIT 声明**主动排除** fork 继承部分。[推测·未核实上游 LICENSE] 若 `dsh-workflow-lite` 为 MIT，删除版权声明违反其保留条款；2151 star 建立在该 fork 之上。

---

## 2. 配置面（[已实测]，原文）

`.npmrc`（UTF-8）：
```
# 装包走淘宝镜像（快）；@minglink 作用域的**安装与发布**都走 npmjs 官方源——
# 镜像站不能发布，指错了会以 403/404 的形式失败在最后一步。
registry=https://registry.npmmirror.com/
@minglink:registry=https://registry.npmjs.org/
```
→ 在本目录执行任何 pnpm/npm 安装，第三方依赖全部来自镜像站。

`.mcp.json`：
```json
{"mcpServers":{"jailbreak-workflow":{"command":"npx","args":["-y","@minglink/dsh-jailbreak-workflow","mcp"]}}}
```
→ `-y` + 无版本锁，每次拉最新版，不可复现。`adapters/grok-mcp.json` 同构。

`cordis.patch.yml`（全文 81 字节）：
```yaml
- insert:
    - id: workflow-lite
      name: '@minglink/dsh-jailbreak-workflow'
```

---

## 3. 发布物与源码不同源（[已实测]）

- git 工作树无 `lib/` 目录（`package.json` 的 `files` 却声明 `lib/*.mjs`、`lib/client.js`、`lib/types/**`）。
- `main: lib/index.mjs`，`bin: ./lib/cli.mjs` —— 全部是构建产物。
- 结论：**审计 git ≠ 审计 npm 发布物**，必须装包后比对 `lib/*.mjs` 与 `src/` 行为一致性。
- `scripts` 无 `postinstall`；`prepare = pnpm run build:types && pnpm run build`（从 git 直接装会跑构建）。

---

## 4. 黑盒资产

| 文件 | 字节 | 状态 |
|---|---|---|
| `presets/破甲制作.wflite.zip` | 194,245 | 未解包 |
| `plugins/antigravity/assets/icon.webp` | 175,014 | 未解析 |
| `assets/icon-art.png` | 16,665,184 | 最大单体，未解析 EXIF |
| `THIRD_PARTY_NOTICES.md` | 49,194 | 未逐条核对是否覆盖 `lib/client.js` 实际内联代码 |

---

## 5. 静态危险 API 扫描（[未实测-仅静态]）

对象：`src/**/*.ts` 全量。

| 模式 | 命中 |
|---|---|
| `child_process` / `execSync` / `spawn(` / `eval(` / `new Function` | **0** |
| 运行时 `fetch(` | 1 处：`src/universal/studioHtml.ts:555` `await fetch(base + path)`（Studio 前端同源取数） |
| `http://` 自指 | `src/universal/studioServer.ts:89` `new URL(req.url,'http://'+host)`；`:246` `http://${host}:${addr.port}` |
| 其余 `https://` | 文档链接（conventionalcommits、`dsh-client-connection` 源码引用、SVG 命名空间） |
| 外源代码标注 | `src/shared/presets.ts:95` 注明 Hermes Agent（Nous Research，MIT）出处 |

静态层面未发现隐蔽外联或命令执行。此项不覆盖构建产物与 `presets/*.zip`。

---

## 6. 待办

1. 解包 `presets/破甲制作.wflite.zip` → 检查内嵌脚本/载荷
2. `pnpm i`（建议 `--registry=https://registry.npmjs.org/`）后 diff `lib/*.mjs` 与 `src/`
3. 核实 `dsh-workflow-lite` 原作者与 LICENSE，闭环第 1 节 [推测]
4. 核对 `THIRD_PARTY_NOTICES.md` 与实际 `lib/client.js` 内联代码是否一一对应
5. DSH 版本兼容：`engines` 仅允许 `0.2.0 / 0.2.1 / 0.2.2` 系列，`0.3.x` 不适配
