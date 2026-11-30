# writing-guidelines · 让 Agent 写出人话的写作与审稿套件

一套可直接放进个人 harness 的写作规范、去 AI 腔黑名单、五步审稿标准与自动拦截 Hook。

很多时候你觉得 AI 写的东西「一眼假」，问题出在没有把规则固化成上下文文件和硬拦截机制。这套文件把写作约束拆成三道关口：

1. **写前约束**：`写作规则速查.md` + `写作风格.md`（定结构、定句式、定叙事弧线）
2. **写时硬拦**：`AI腔黑名单.txt` + `hooks/ai-tone-guard.sh`（写入草稿时自动扫描禁词、正则句式、伪口语复读与填表循环，命中直接阻断并提示重写）
3. **写后审稿**：`审稿标准.md`（反向大纲诊断 → 核心 6 项 → 红队与钢铁人测试 → 终极三问 → 排序输出改写方案）

## 词云速览

![AI 腔黑名单禁用范围词云全景图](visuals/AI腔黑名单词云图.svg)

## 文件清单

| 文件 | 干什么 | 什么时候读 / 用 |
|------|--------|-----------------|
| [写作规则速查.md](写作规则速查.md) | 一页看全主力文风、去 AI 腔 8 法和通用底线 | 每次写稿前必读 |
| [写作风格.md](写作风格.md) | 8 条写作铁律、3 种标准叙事弧线、口播原则、语言偏好对照 | 写长文、教程、盘点稿前对齐语感 |
| [审稿标准.md](审稿标准.md) | 五步审稿流程（含反向大纲诊断、红队挑刺、钢铁人测试） | 初稿完成后，建议新开独立上下文审稿 |
| [AI腔黑名单.txt](AI腔黑名单.txt) | 10 类跨题材去 AI 腔正反例 + 85 条字面禁词 + 14 条正则句式 + 10 个复读槽位 | Agent 必读 + Hook 脚本直接读取 |
| [hooks/ai-tone-guard.sh](hooks/ai-tone-guard.sh) | 自动守门脚本，支持字面词、正则、复读次数和结构性套路检测 | 接入 Claude Code 等支持 Hook 的 Agent |
| [visuals/AI腔黑名单词云图.svg](visuals/AI腔黑名单词云图.svg) | 8 大禁用域与人话替换速查图 | 可直接嵌入文档或发团队对齐 |
| [visuals/审稿标准流程图.html](visuals/审稿标准流程图.html) | 五步审稿流程交互卡片（支持深浅色切换） | 浏览器打开查阅 |

## 怎么接入你的 harness

### 1. 复制到你的仓库，并在 `AGENTS.md` 加指针

把 `writing-guidelines/` 下的 Markdown 和黑名单放进你自己的画像/规范目录（例如 `1 me/profile/`），在根目录 `AGENTS.md` 里加上一行路由：

```markdown
| 要做的事 | 先读 |
|---|---|
| 写文章、教程、脚本 | `1 me/profile/写作规则速查.md`，再读 `1 me/profile/写作风格.md` |
| 审稿与改稿 | `1 me/profile/审稿标准.md` 与 `1 me/profile/AI腔黑名单.txt` |
```

> 记得把 `写作风格.md` 和 `审稿标准.md` 里的 `[你的名字]`、`[你的核心定位与主题方向]` 换成你自己的信息，再补上 1～2 篇你最满意的个人历史定稿作为范文，Agent 对齐语气的效果会明显更好。

### 2. 开启自动拦截 Hook（以 Claude Code 为例）

给脚本加执行权限：

```bash
chmod +x writing-guidelines/hooks/ai-tone-guard.sh
```

在 `~/.claude/settings.json`（或项目级 `.claude/settings.json`）的 `hooks.PostToolUse` 中挂上脚本：

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Write|Edit|MultiEdit",
        "hooks": [
          {
            "type": "command",
            "command": "AI_TONE_GUARD_DIR='/content/' AI_TONE_BLACKLIST='/你的路径/AI腔黑名单.txt' /你的路径/ai-tone-guard.sh"
          }
        ]
      }
    ]
  }
}
```

可配置环境变量：

- `AI_TONE_GUARD_DIR`：只拦截路径包含该子串的 `.md` 文件（例如 `/content/` 或 `/articles/`）。留空则对所有写入的 `.md` 文件生效。
- `AI_TONE_BLACKLIST`：自定义黑名单路径。留空时默认读取脚本上级目录的 `AI腔黑名单.txt`。

也可以在终端里手动对单篇文章跑一次检查：

```bash
writing-guidelines/hooks/ai-tone-guard.sh --file path/to/draft.md
```

### 3. 独立上下文红队审稿提示词

写完初稿后，新开一个干净的对话窗口，发送：

```text
请以「最挑剔的资深同行」视角审阅 <文章路径>，严格按照 writing-guidelines/审稿标准.md 的五步流程执行，同步对照 写作规则速查.md 和 AI腔黑名单.txt。禁止客套夸赞，最后按「结构调整 > 论点补强 > 表达去味」给出可直接落地的改写示例。
```
