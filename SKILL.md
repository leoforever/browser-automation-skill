---
name: openclaw-browser-automation
description: "Browser automation using OpenClaw's managed browser profile. Use when needing to: open web pages, search the web, interact with elements (click/type/select), capture screenshots or snapshots, handle file downloads/uploads, manage browser state (cookies/storage), or debug web pages. Supports both CLI commands and browser tool calls."
---

# Browser Automation Skill

Automate browser interactions using OpenClaw's dedicated Chrome/Brave/Edge/Chromium profile.

---

## ⚡ Decision Guide: Browser vs Web Search

**Use `web_search` / `web_fetch` for:**
- News, general web search queries
- Reading public articles and content
- Fast stock price checks (see stock-trading SKILL for dedicated API)

**Use browser automation for:**
- **用户明确要求使用特定网站时（如"用豆包查找"）** — 必须遵守用户意图
- Login-required operations (submit forms, interact with authenticated pages)
- Clicking through multistep web app flows
- **AI chatbot research (Doubao)** — 用户明确要求时，获取豆包整理的个性化内容
- Capturing screenshots of authenticated/dynamic content
- File downloads that require clicking

> 🔑 Rule of thumb: 如果用户明确说"用XX网站"，就必须用浏览器打开该网站，不能擅自换成 web_search。

---

## Quick Start

```bash
# 🚀 智能打开（推荐）- 自动检测浏览器状态，复用已运行实例
~/.openclaw/workspace/skills/browser-automation/scripts/smart-open.sh <url>

# 示例：打开百度
~/.openclaw/workspace/skills/browser-automation/scripts/smart-open.sh https://www.baidu.com

# 🚀 快速搜索（无需打开浏览器）
web_search "2026年5月7日 A股涨停"
web_fetch https://example.com/article

# 浏览器交互（需要登录/操作时）
openclaw browser snapshot --efficient          # 优先用这个，比 --interactive 快
openclaw browser type e12 "query" --submit
openclaw browser evaluate --fn "document.body?.innerText?.slice(0,5000)"
openclaw browser screenshot
```

### 智能浏览器启动脚本

**`scripts/smart-open.sh`** — 自动检测浏览器是否已运行，避免重复启动：

| 场景 | 行为 |
|------|------|
| 浏览器未运行 | 启动浏览器 → 打开 URL |
| 浏览器已运行 | 直接打开 URL（跳过启动） |
| 同一 URL 已打开 | 浏览器自动复用 tab |

> ⚠️ 不要直接用 `openclaw browser start` 再 `open` — 每次都会启动新实例。用 `smart-open.sh` 代替。

### 一键自动填写表单

```bash
node ~/.openclaw/workspace/skills/browser-automation/scripts/auto-fill.js <url> [fields-json]

# 示例
node ~/.openclaw/workspace/skills/browser-automation/scripts/auto-fill.js \
  https://example.com/form '{"姓名":"张三","邮箱":"test@example.com"}'

`auto-fill.js` 会自动检测当前 tab 是否有目标页面，有则复用，无则新建。
```

## Core Workflow（优化版）

1. **Open** → `smart-open.sh <url>` (自动检测浏览器状态，复用已运行实例)
2. **Snapshot** → `openclaw browser snapshot --efficient` (get refs, fast mode)
3. **Act** → `openclaw browser click/type <ref>` (use refs from snapshot)
4. **Wait** → `openclaw browser wait --text <text>` (short, targeted wait)
5. **Extract** → 根据网站类型选择合适方法（见下方网站类型工作流）

## Ref Types

| Type | Source | Example |
|------|--------|---------|
| Numeric | AI snapshot (default) | `12`, `23` |
| Role | Interactive snapshot | `e12`, `e23` |

**Important:** Refs expire after navigation. Re-run `snapshot` first.

## 🌐 网站类型工作流

不同类型网站需要不同的操作策略！

---

### 类型一：AI 对话机器人（豆包、ChatGPT 等）

**特征：** 流式输出、左侧有对话列表、右侧聊天区域动态生成内容

**⚠️ 核心陷阱：**
- `snapshot --efficient` 只获取左侧边栏链接，**无法看到右侧聊天内容**
- `evaluate` 和 `wait --text` 在流式页面上经常超时
- 不要用 `snapshot` 判断内容是否加载完成

**正确工作流：**
```bash
# 1. 打开网站
~/.openclaw/workspace/skills/browser-automation/scripts/smart-open.sh https://www.doubao.com

# 2. 获取页面元素（只能看到侧边栏链接）
openclaw browser snapshot --efficient

# 3. 直接点击目标链接（如"今日热点新闻"）
openclaw browser click e4

# 4. ⏰ 等待内容生成（AI 生成需要几秒到几十秒）
sleep 5

# 5. 截图查看内容是否还在生成中
openclaw browser screenshot

# 6. 如果内容还在生成，每隔3-5秒再截一张对比
# 判断标准：相邻两张截图内容有变化 → 还在生成；连续5张一样 → 卡住

# 7. 内容生成完毕后，用 evaluate 提取文本
openclaw browser evaluate --fn "document.body?.innerText?.slice(0,8000)"
```

**卡住判断标准：**
```
❌ 错误判断：snapshot 结果没变化 → 认为卡住了
    （snapshot 只抓侧边栏，聊天内容在右侧它看不到）

✅ 正确判断：连续截图对比，相邻两张完全一样 → 才可能是卡住
    截图1: [首条新闻]
    截图2: [首条新闻 + 第二条]
    截图3: [首条新闻 + 第二条 + 第三条] → 内容在增加，继续等！
    截图4: [首条新闻 + 第二条 + 第三条]
    截图5: [首条新闻 + 第二条 + 第三条] → 连续2张一样，再等一张确认
    截图6: [首条新闻 + 第二条 + 第三条] → 连续3张一样，大概率卡住
```

**超时处理：** 如果命令超时，先 `screenshot` 确认页面状态，不要直接放弃。

---

### 类型二：传统搜索引擎（百度、Google、Bing）

**特征：** 有搜索输入框、搜索结果页内容丰富

**正确工作流：**
```bash
# 1. 打开网站
~/.openclaw/workspace/skills/browser-automation/scripts/smart-open.sh https://www.baidu.com

# 2. 获取页面元素
openclaw browser snapshot --efficient

# 3. 找到搜索框 ref，输入内容并提交
openclaw browser type e14 "搜索内容" --submit

# 4. 等待加载（可用 wait --load domcontentloaded）
openclaw browser wait --load domcontentloaded

# 5. ✅ evaluate 直接提取完整文本内容（效果很好）
openclaw browser evaluate --fn "document.body?.innerText?.slice(0,8000)"
```

**优点：** `evaluate` 在搜索结果页上非常高效，返回完整文本。

---

### 类型三：普通内容网站（新闻、博客、文档）

**特征：** 以阅读为主，无复杂交互

**正确工作流：**
```bash
# 1. 直接打开目标 URL
~/.openclaw/workspace/skills/browser-automation/scripts/smart-open.sh https://example.com/article

# 2. 等待加载
openclaw browser wait --load domcontentloaded

# 3. ✅ evaluate 提取正文
openclaw browser evaluate --fn "document.body?.innerText?.slice(0,5000)"
```

---

### 类型四：需要登录的 Web 应用

**特征：** 有登录状态、个性化内容

**正确工作流：**
```bash
# 1. 打开登录页
smart-open.sh https://example.com/login

# 2. 填表单
openclaw browser fill --fields '[{"ref":"1","value":"用户名"},{"ref":"2","value":"密码"}]'

# 3. 提交后等待跳转
openclaw browser wait --url "**/dashboard"

# 4. 继续操作
```

---

### 快速选择指南

| 网站类型 | 首选提取方法 | 原因 |
|---------|-------------|------|
| AI 对话机器人 | `screenshot` + `read` | evaluate 超时，流式内容需视觉判断 |
| 搜索引擎 | `evaluate` | 内容稳定，evaluate ~2-5s 即可获取 |
| 内容网站 | `evaluate` | 同上 |
| 需要登录的 | `snapshot` + `click` | 交互驱动，元素操作为主 |

---

## Key Commands

### Navigation & Tabs
```bash
openclaw browser open https://example.com
openclaw browser navigate https://example.com
openclaw browser tab new
openclaw browser tabs
```

### Snapshots (Required Before Actions)
```bash
openclaw browser snapshot --efficient        # ✅ Fast mode: equivalent to --interactive --compact --depth 6
openclaw browser snapshot --interactive      # Full interactive snapshot (slower, heavier pages)
openclaw browser snapshot --labels           # With screenshot overlay
```

### Actions
```bash
openclaw browser click e12
openclaw browser type e23 "text" --submit
openclaw browser press Enter
openclaw browser select e9 OptionA
openclaw browser fill --fields '[{"ref":"1","value":"Ada"}]'
```

### Wait Conditions
```bash
openclaw browser wait --text "Done"         # ✅ Preferred: wait for specific text
openclaw browser wait --url "**/dashboard"  # ✅ Preferred: wait for URL change
openclaw browser wait --load domcontentloaded  # ✅ Preferred: faster than networkidle
# ❌ Avoid: wait --load networkidle (too slow on heavy/chat apps)
```

> ⚠️ `networkidle` waits for ALL network requests to finish — this never completes on AI chatbots, live dashboards, or streaming pages. Use `--text` or `--url` instead.

### JavaScript Evaluation (Fast Text Extraction)
```bash
# 提取页面文本内容 - 比截图+图像分析快10倍
openclaw browser evaluate --fn "document.body?.innerText?.slice(0,5000)"

# 提取特定元素内容
openclaw browser evaluate --fn "document.querySelector('.message')?.innerText"

# 执行任意JS获取结构化数据
openclaw browser evaluate --fn "JSON.stringify({title: document.title, url: location.href})"
```

> 💡 **Use evaluate INSTEAD of screenshot+image for text content.** Screenshot is ~60s+ on heavy pages; evaluate is ~2-5s and returns text directly.

### Screenshots
```bash
openclaw browser screenshot                    # Viewport only
openclaw browser screenshot --full-page      # Full page
openclaw browser screenshot --ref e12         # Specific element
```

### State Management
```bash
openclaw browser cookies
openclaw browser storage local get/set/clear
openclaw browser set headers --headers-json '{"X-Custom":"1"}'
openclaw browser set timezone America/Shanghai
```

### Debugging
```bash
openclaw browser console --level error
openclaw browser errors --clear
openclaw browser trace start/stop
openclaw browser highlight e12
```

## File Handling

```bash
# Download (arm BEFORE triggering)
openclaw browser download e12 filename.pdf
openclaw browser waitfordownload filename.pdf

# Upload (arm BEFORE triggering)
openclaw browser upload /path/to/file.pdf
```

## Configuration

Ensure browser is enabled in `~/.openclaw/openclaw.json`:

```json5
{
  browser: { enabled: true, defaultProfile: "openclaw" },
  plugins: { entries: { browser: { enabled: true } } }
}
```

If `plugins.allow` is set, include `"browser"` in the list.

## Profiles

- `openclaw` (default) - Isolated managed browser
- `user` - Attach to user's signed-in Chrome (requires approval)

Use `--browser-profile <name>` to specify.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Action fails | Re-run `snapshot`, use fresh ref |
| Playwright missing | `npx playwright install chromium` |
| Browser won't start | Check config, restart Gateway |
| Refs not working | Refs expire - snapshot first |
| Snapshot too slow / killed | Use `--efficient` mode; avoid `networkidle` |
| Command timeout | Use longer timeout (60s) for open/navigate commands |
| AI chatbot page hangs | Never use `networkidle`; use `--text` or `--url` instead |
| Screenshot slow/killed on heavy pages | Use `evaluate --fn "document.body?.innerText"` instead — 2s vs 60s+ |
| Need text from page but snapshot is messy | `evaluate --fn "document.body?.innerText?.slice(0,3000)"` returns clean text directly |
| Browser seems hung / commands timeout | Browser CDP may be stuck — try `pkill chromium` to kill and restart |
| AI 聊天页内容没变化 | 不要用 snapshot 判断，用连续截图对比；snapshot 只抓侧边栏 |
| evaluate 超时 | 流式页面正常现象，改用 screenshot + read |
| wait --text 失败 | 流式页面不适合用 --text 等待，改用固定时间等待 |
| 命令 SIGKILL | 大部分是超时非主动杀死，先 screenshot 确认状态 |

## Performance Notes

- **Keep browser warm:** Don't `stop` between tasks — re-use the running instance
- **Use `--efficient` snapshot:** `--interactive --compact --depth 6` bundled; 3-5x faster than full `--interactive`
- **Avoid `networkidle`:** Use `--domcontentloaded` or `--text` waits instead; networkidle hangs on streaming/chat pages
- **Use evaluate for text extraction:** `browser evaluate --fn "document.body?.innerText"` is ~2s and returns text directly — **搜索引擎和内容网站首选此方法**
- **Use screenshot for AI chatbots:** 流式页面 evaluate 会超时，用 screenshot + read 获取内容
- **AI 聊天页不要用 snapshot 判断加载状态：** snapshot 只抓侧边栏，右侧聊天内容它看不到
- **Recommended timeout:** 60s for `open`/`navigate`, 30s for `snapshot --efficient`, 40s for `evaluate`
- **Snapshot before action:** Always run fresh `snapshot` before `click`/`type` since refs expire
- **Exit codes:** SIGKILL (128+9) often means timeout — check actual output
- **Chinese websites:** Works well with Baidu, Doubao, Bing; for search use `web_search` instead
- **连续截图判断法：** 等待 AI 生成内容时，每3-5秒截一张，内容有变化说明在生成，完全一样再等一张确认

## Tested Commands

All commands tested on Linux with Chromium:

| Command | Status |
|---------|--------|
| status, tabs, tab new | ✅ PASS |
| open, navigate | ✅ PASS |
| snapshot (all modes) | ✅ PASS |
| click, type, press | ✅ PASS |
| wait --load | ✅ PASS |
| screenshot | ✅ PASS |
| cookies, storage | ✅ PASS |
| errors, console | ✅ PASS |
| resize, set timezone | ✅ PASS |

## Detailed Reference

For complete command reference with all options, see:
- [references/commands.md](references/commands.md) - Full CLI reference
- [references/examples.md](references/examples.md) - Common workflows

## Security

- Browser control is loopback-only
- `evaluate` and `wait --fn` execute arbitrary JS - disable with `browser.evaluateEnabled=false` if not needed
- Treat sessions as sensitive (may contain logins)

---

**Version:** 1.1  
**Created:** 2026-04-10  
**Updated:** 2026-05-08 — 增加网站类型工作流（AI对话机器人、搜索引擎、内容网站），优化卡住判断标准
