# 弈境（YI JING）· 端到端 QA 与可访问性审查报告

- **审查角色**：独立 QA / 可访问性审查（general-purpose-3），只读产品文件
- **被测版本**：`index.html`（02:02）、`js/app.js`（02:13，含 ARIA 线性 radiogroup 键盘）、`css/style.css`（02:08）、`js/board-renderer.js`（01:53）
- **环境**：Windows，Node v22.23.4，无头 Edge（CDP，`tests/cdp.js`），本地服务 `http://127.0.0.1:8765/index.html`；`file:///D:/weiqi/index.html` 直开单独验证；全程离线、无外部请求
- **运行命令**：`node tests/qa-e2e.js`（可用 `QA_BASE` 覆盖地址）
- **最终结果**：**16 / 16 项通过，0 项失败，脚本退出码 0**（`node tests/qa-e2e.js > log 2>&1; echo $?` → `0`；单轮约 2 分 30 秒）
- **产物**：`tests/qa-e2e.js`、`tests/qa-audit.js`、`.preview/qa-e2e-run.log`、`.preview/qa-e2e-results.json`、`.preview/qa-e2e-*.png`（32 张截图）

> 说明：本报告归档自独立 QA 子智能体的最终审查。测试脚本运行时会把截图、日志与 JSON 结果重新生成到 `.preview/`（运行 `node tests/qa-e2e.js` 即可复现）；交付目录中的 `.preview/` 临时文件已清理。
>
> 说明：本报告的“最终结果”对应产品冻结后的最后一轮完整执行（日志 `.preview/qa-e2e-run.log`）。审查过程中曾发现的真实问题（移动端触摸目标、360px 浮尘越界、早期停一手误触、h1 缺失、思考中侧栏 30px 位移导致误点）均已由主智能体修复，并在最终轮中复测通过，列于第 2 节备查。

---

## 1. 问题清单

### P0（阻断）— 无

### P1（重要）— 无未解决项

### P2（一般）— 无未解决项

> 审查局限（非产品缺陷）：无头浏览器无法运行真实读屏器/真机触摸；可访问性结论来自 DOM/ARIA 语义、计算样式、真实键盘（Tab/Shift+Tab/方向键/Enter/Escape）与真实鼠标事件，以及 WCAG 相对亮度公式计算。

### P3（打磨 / 观察项）

#### P3-1 玩家落子后、AI 给出新研判前，评估条短暂显示上一手数值
- **位置**：`js/app.js` `handleSelect()`（玩家落子分支未重置 `state.evalBlackWin`）
- **复现步骤**：
  1. 9 路 / 高手 / 执黑开局，点击「提示」等待推荐出现（实测黑方胜率 38.6%，评估条显示 38.6%）；
  2. 点击推荐点（或任意合法点）落子，AI 进入思考；
  3. 观察评估条与 `#black-winrate`。
- **实际**：落子后评估条仍显示 38.6% / 61.4%（上一手提示的数值），直到 AI 的实时进度或应手结果到达（约 0.3–2.3 秒）才更新；若玩家下在非推荐点，这段时间显示的是“另一个局面”的胜率，且 `#analysis-live-text` 仍为「推演中」。
- **期望**：落子瞬间将评估归 50.0% 或切换为“研判中”占位（与悔棋/新局后归 50.0% 的行为一致），避免旧数值与新落子不一致。
- **证据**：`.preview/qa-e2e-run.log` T05 注释（`落子后…评估条仍显示上一手数值 38.6%`）；T05 其余断言（落子后 analysis 清空、标记清除、AI 应手后评估同步）全部通过。
- **严重级别理由**：仅持续到 AI 应手，不影响行棋/胜负/可操作性。

#### P3-2 认输确认弹窗打开期间，AI 仍会完成当前应手
- **位置**：`js/app.js` `askResign()` / `handleAIResult()`（AI 结果落地不检查 `state.modalOpen`）
- **复现步骤**：9 路 / 入门 / 执黑，点击棋盘落子（进入“玄机思考中”），约 0.2–0.4 秒内点「认输」打开确认弹窗，等待并点「确认认输」。
- **实际**：弹窗打开期间 AI 可能已完成应手（棋盘多出 1 枚白子、手数 1 → 2）；确认认输后仍正确判负：`result.reason='resign'`、`winner=白方`、`playerWon=false`、`score=null`、弹窗分数显示「—」、标题「白方中盘胜」、生涯负场 +1、AI 之后不再落子。若 AI 尚未应手，则手数保持 1 且白子为 0。
- **期望（可选优化）**：打开认输确认时暂停 AI 结果落地（或取消当前思考），使确认后的盘面与弹窗打开时一致；或在确认文案中说明“玄机可能已完成应手”。
- **证据**：独立探针实测 `confirm open {phase:'thinking', mn:1, b:1, w:0}` → 点击确认后 `{phase:'over', mn:2, b:1, w:1, res:'resign'}`；T12 已按“确认后手数不再增加、棋子数=手数−提子数、判负字段正确”断言通过；T12 注释在触发该情形时记录“确认认输期间 AI 已完成应手”。
- **严重级别理由**：结果与文案均正确，仅盘面多出 AI 的最后一手，属一致性细节。

#### P3-3 新局弹窗内 3 个 `.opt-group` 分区无 `aria-label` / `aria-labelledby`
- **位置**：`index.html` `#modal-new` 内 `<section class="opt-group">`（棋盘规格 / 对手强度 / 执子选择）
- **实际**：分区标题为 `<span class="opt-label">`，未与 `<section>` 建立 `aria-labelledby` 关联；其内部 `role="radiogroup"` 均有 `aria-label`（棋盘规格 / 对手强度 / 执子选择），读屏器逐组浏览时名称完整。
- **期望**：可给 `<section>` 增加 `aria-labelledby` 指向对应 `.opt-label`（低优先级）。
- **证据**：T15 输出 `sectionMissing: ['opt-group','opt-group','opt-group']`；主界面 5 个 section 全部有可访问名称。
- **严重级别理由**：不影响 radiogroup 的朗读与键盘操作。

#### P3-4 无“跳到主内容”链接、无 `<nav>` 地标
- **实际**：页面为单页工具型布局，`header / main / aside` 地标齐全，无导航栏与 skip-link。
- **评估**：Tab 顺序第一站为 `#board` 之前的品牌链接（`a.brand` 为装饰性链接，点击被 `preventDefault`），到达棋盘只需 3–4 次 Tab；可接受，仅记录。
- **证据**：T15 注释（`skipLink=false`、`landmarks.nav=0`）。

#### P3-5 测试脚本侧观察（非产品缺陷）
- 终局用例 T11 中“玩家”由页面内 `GoAI.GoSearch(…, {level:'casual', timeMs:25, maxSims:35, random:0.2})` 代打，棋力明显弱于「入门」AI：单局 74–86 次迭代、约 33–45 秒；极端一局玩家黑子被全部提光（黑 0 子、白 81 子、共 164 手），数子仍自洽（白 81 + 贴目 7.5 = 88.5，黑 0，白胜 88.5 子，结果弹窗/比分/印章/战绩与 `getScore()` 完全一致）。因此 T11 的合理性断言为“0 ≤ 黑白子数 ≤ 81 且盘面有子”，加上逐字段与 `getScore()` 对照。
- 旧局终局弹窗/确认弹窗的入场动画为 0.34s；测试在弹窗打开后等待 ≥0.4s 再以真实鼠标点击按钮，避免动画位移导致坐标漂移（早期脚本“漏点确认按钮”的失败均为脚本自身原因，非产品问题）。

---

## 2. 审查过程中发现并已修复的问题（最终轮复测通过）

| 级别 | 问题（修复前实测） | 复现/证据 | 最终轮验证 |
|---|---|---|---|
| P1（已修） | 390×844 移动端 `#btn-influence`（形势）仅 68.9×32，`.modal-close` 仅 36×36，小于 44×44 | 第 1 轮 T03：`main:#btn-influence(68.9×32), modal-new:.modal-close(36×36)`；截图 `qa-e2e-mobile-390*.png` | T03 PASS：`#btn-influence 77×44`、`.modal-close 44×44`，主界面+新局弹窗+确认弹窗共 23 个控件全部 ≥44×44 |
| P2（已修） | 360×740 下 2 个背景浮尘 `span.dust` 越出右边界（right 367 / 366 > 360） | 第 1 轮 T02 `bad: [{cls:'dust', left:364, right:367}…]` | T02 PASS：360×740 `scrollWidth 360 = innerWidth 360`，无越界元素 |
| P2（已修） | 早期点「停一手」直接生效，空盘易误触并把先手让给 AI（AI 常同停→直接终局） | 审查期间空盘 pass 后 AI 也 pass 进入 two_pass（白胜 7.5） | T07 PASS：早期先弹确认（kicker「停一手」/标题「棋局尚早，确定停一手？」/按钮「确认停一手」，primary 样式）；取消不生效、焦点回 `#btn-pass`；确认后棋谱「停一手」、thinking、passes=1；本轮 AI 也停一手，正确进入 two_pass 终局（白胜 7.5 子、黑 0 / 白 7.5、印章「负」、战绩负+1、「再来一局」正常） |
| P2（已修） | 思考中侧栏布局上移约 30px（`#btn-undo` top 785→755，AI 应手后 776），真实点击易偏移 | 独立探针：`before undo.top=785` → `thinking undo.top=755` | T06 PASS：落子后 ~100ms 内真实鼠标点击悔棋稳定生效；思考中悔棋、AI 落子后连退两手、执白保留 AI 开局均通过 |
| P2（已修） | 页面缺少 `<h1>` 文档主标题 | 第 1 轮 T15：`h1=0`，仅 3 个 h2 | T15 PASS：`H1 “弈境 · 与玄机对弈的围棋游戏”(sr-only)` + h2 分区标题 |
| P3（已改） | 结果弹窗副标题文案精简为「白方含贴目 7.5 子」 | T11 文案断言 | T11 PASS：副标题匹配 `你执黑，惜败一局。共 N 手，白方含贴目 7.5 子。`（修复后一轮实测终局 147 手；断言按运行时手数动态生成） |

> 另：对手强度 2×2 网格的方向键改为 WAI-ARIA 线性循环（左/上=上一项、右/下=下一项、首尾回绕）后，T08 已按新语义全部断言通过：`高手→ArrowRight→宗师`、`宗师→ArrowUp→高手`、`高手→ArrowLeft→进阶`、`进阶→ArrowUp→入门`、`入门→ArrowUp→宗师(回绕)`、`宗师→ArrowDown→入门(回绕)`、`入门→ArrowDown→进阶→Down→高手`；棋盘规格组三选一循环、执子组二选一循环同样通过。

---

## 3. 最终轮用例结果（16 / 16 PASS）

| 用例 | 覆盖内容 | 关键证据 |
|---|---|---|
| T01 PASS | 首屏加载（1440×900，高手/9 路/执黑/音效开）：无异常、无 console error、`scrollWidth=1440 ≤ innerWidth`、`scrollHeight=900 ≤ innerHeight+1`；全部本地资源（css + 6 个 js），无外链；初始文案/按钮/aria 状态 | 日志 T01；`qa-e2e-initial.png` |
| T02 PASS | 1366×768、1024×768、768×1024、390×844(mobile,dpr2)、360×740(mobile)：`scrollWidth == innerWidth`，无越界元素，棋盘完整在视口内；1366×768 一屏无纵向滚动（scroll 1366×768）；1024×768 一屏；768/390/360 纵向滚动为预期（1609/1390/1360） | 日志 T02 注释；`qa-e2e-1366.png`、`qa-e2e-mobile-390.png` |
| T03 PASS | 390×844 触摸目标按“当前可见层”审查：主界面 9 个控件、新局弹窗 12 个、确认弹窗 2 个（合计 23 个）均 ≥44×44 | 23 个控件 0 个小于 44×44；`qa-e2e-mobile-390-modal.png` |
| T04 PASS | 主流程（高手）：真实鼠标点 E5 → thinking（turn-text「玄机正在推演…」、停一手/提示禁用、认输可用、body.is-thinking、实时标签「推演中」）→ 思考中候选点实时出现（source=live）→ AI 应手（moveNumber 2、棋谱 E5+AI 落点、候选 3 条 A/B/C 且 aria 同步、评估文本/aria 同步、统计已更新、提子数同步、回合恢复）；再连续 3 手，共 8 手，棋子数=手数−提子数、黑子数=黑落子−被提 | 日志 T04；`qa-e2e-thinking.png`、`qa-e2e-after-ai.png`、`qa-e2e-midgame.png` |
| T05 PASS | 提示：计算中（hintThinking、按钮禁用、aria-busy=true、标题/实时标签）→ 完成（hint.pos 为空点且合法、source=hint、按钮恢复、候选 A=推荐点、状态标题「玄机推荐 · 坐标」、翠玉标记 A、toast 含胜率）→ 点推荐点落子（hint 清除、analysis 清空、标记清空、AI 应手、候选恢复 AI 源）→ 再提示后另选他点（同样清除并正常应手）→ 提示计算中直接落子（取消提示、不报错、迟到的提示结果不覆盖 AI 分析/标记） | 日志 T05；`qa-e2e-hint.png`、`qa-e2e-hint-cancel.png`；P3-1 记录 |
| T06 PASS | 悔棋：无玩家落子时 disabled；落子后 <100ms 真实点击悔棋（悔棋前 phase=thinking、手数 1）→ 回到 0 手、空盘、棋谱/候选/评估/按钮恢复，等待 2.7s AI 未落子、无迟到分析、渲染器为空；AI 应手后悔棋 → 连退 2 手（0 手、评估 50.0%、aria 50.0%、统计占位、渲染器清空、不发 AI）；执白：AI 开局思考中/开局后未落子时悔棋 disabled，玩家落子后思考中悔棋只撤玩家一手（保留 AI 开局 1 手、黑子 1、白子 0、lastMove=AI 落点），等待 2.8s AI 不再落子 | 日志 T06；`qa-e2e-undo-after-ai.png`、`qa-e2e-undo-white.png` |
| T07 PASS | 停一手：早期确认弹窗（文案/样式/焦点/aria、取消与 ESC 不生效、焦点回归）；确认后进入 thinking、手数 1、passes 1、棋谱显示「停一手」+ is-pass 样式格、棋盘无子、toast「你停了一手」；本轮 AI 也停一手 → passes 2、two_pass 终局（白胜、白 7.5、黑 0；结果弹窗字段/印章/战绩负+1/「再来一局」重置）全部校验通过 | 日志 T07；`qa-e2e-pass-confirm.png`、`qa-e2e-pass-thinking.png` |
| T08 PASS | 新局弹窗：真实点击打开（焦点 `#btn-start-game`、record-line 战绩文案、dialog 属性、选中项回显）；ESC / 点击遮罩 / 取消均关闭且焦点回 `#btn-new`；方向键：size 组循环、level 组线性循环（含首尾回绕）、color 组循环，焦点与 aria-checked/draft 同步；13 路/进阶/执白 → match-title「13 路 · 中国规则」、徽标「进阶」「执白」、toast、localStorage、AI 黑先落子合法（13×13 内黑子、无提子/停手）并回到玩家回合、渲染器 169 点、候选/评估同步；19 路/进阶/执白 → 渲染器 361 点、AI 先手合法；刷新后设置与徽标持久化，AI 再次先行 | 日志 T08；`qa-e2e-modal-new.png`、`qa-e2e-modal-13.png`、`qa-e2e-modal-19.png`、`qa-e2e-13-after-ai.png`、`qa-e2e-19-after-ai.png`、`qa-e2e-persist-19.png` |
| T09 PASS | 键盘（19 路执白）：聚焦 `#board`（tabindex=0、role=application、aria-label）；方向键首次居中后移动（181/200/199/180），上/左边界钳制不越界；游标移到 AI 已有棋子按 Enter → 不落子、toast「此处已有棋子」error、无异常；移到合法空点 Enter → 落白子、进入 thinking、游标复位；AI 应手后候选/评估同步；Escape 清游标；无游标 Enter 仅将游标置于中心不落子；Tab 后焦点元素匹配 `:focus-visible` 且 outline solid 2px `rgb(159,240,214)`；新局弹窗焦点陷阱：Tab×26 与 Shift+Tab×8 均不逃出、遍历 8+ 控件，ESC 关闭后焦点回 `#btn-new` | 日志 T09；`qa-e2e-keyboard-end.png` |
| T10 PASS | 形势：开启后 `showInfluence=true`、aria-pressed=true、规则位文案=「形势估算 · 黑 x : 白 y」、toast、渲染器收到势力数据（inflSlots.data），再点关闭恢复；音效：关闭/开启时 settings、`SoundFX.enabled`、aria-pressed、aria-label（开启音效/关闭音效）、toast、localStorage 全部同步；`prefers-reduced-motion: reduce`：媒体查询生效、`renderer._reduced=true`、无入场动画、`#dust` 0 子节点、光球/光晕动画 none、过渡≤1ms、设置保持；恢复后 `_reduced=false`、尘粒 18 | 日志 T10；`qa-e2e-influence.png`、`qa-e2e-reduced-motion.png` |
| T11 PASS | 终局 two_pass（9 路/入门/执黑）：空盘点形势只提示不开启；真实落子循环 77 次迭代 / 34.7s / 玩家停一手 4 次，最终「玩家停一手后 AI 也停一手」进入终局；结果弹窗 720ms 内出现：reason=two_pass、passes=2、最后两手为双方 PASS；result/score 与 `getScore()` 逐字段相等（black/white/whiteTotal/margin/winner/komi）、`白方分数 = 白子 + 7.5`、winner 由 diff 符号决定、playerWon=玩家执黑是否胜；标题「X方胜 N 子」、印章胜/负与 is-win/is-lose、比分、副标题（执黑/胜负/手数/「白方含贴目 7.5 子」）、kicker「对局终了 · 数子」；按钮全部禁用、turn-text/状态标题/状态描述/实时标签「终局」、终局评估文本与 aria 同步；生涯战绩 +1 且 localStorage/record-line 同步；「查看棋盘」→ 弹窗关、reviewMode、strip 显示文案与比分一致、焦点 `#btn-strip-again`、body.is-review、按钮禁用；终局后点棋盘空点只提示不落子；strip「再来一局」→ 0 手/空盘/评估 50.0%/aria 50.0%/候选占位/渲染器复位/设置保持/战绩不变，等待 0.9s 无残留 AI 任务 | 日志 T11；`qa-e2e-beginner-start.png`、`qa-e2e-result.png`、`qa-e2e-result-strip.png`、`qa-e2e-after-again.png` |
| T12 PASS | 认输：确认弹窗（kicker「投子认负」/标题「确定认输吗？」/危险按钮/默认焦点「继续对弈」/dialog 属性）；取消与 ESC 均不生效、焦点回 `#btn-resign`、战绩不变；落子后思考中打开确认并点「确认认输」→ 弹窗关、phase=over、reason=resign、winner=白方、playerWon=false、score=null、手数不再增长、棋子数与手数−提子一致、负场 +1 并持久化；结果弹窗「对局终了 · 投子」/「白方中盘胜」/印章「负」is-lose/黑「—」白「—」/副标题「投子认负，玄机（执白）中盘取胜。胜负有时，棋道无涯。」/状态标题「对局终了」/描述「你已投子认负，点击「新局」再战一局。」/黑 1.5% 白 98.5%；等待 2.7s AI 未再落子、busy=false；「再来一局」→ 清空、评估 50.0%、设置保持、战绩不变 | 日志 T12；`qa-e2e-confirm-resign.png`、`qa-e2e-result-resign.png`、`qa-e2e-after-resign-again.png`；P3-2 记录 |
| T13 PASS | Session A 全流程（T01–T12、多次导航/移动端/减弱动效）期间：`Runtime.exceptionThrown` 0 条、console.error 0 条、浏览器 error 日志 0 条（未出现 WebAudio 自动播放提示）；无外部 http(s) 资源；源码静态扫描（index/css/6 个 js，忽略 SVG 命名空间）无外部 URL；运行时资源仅 `css/style.css` 与 6 个本地 js（含 `js/worker.js`） | 日志 T13 |
| T14 PASS | `file:///D:/weiqi/index.html` 直开：`__YIJING__` 就绪、默认 9 路/高手/执黑、无横向溢出；真实点击 E5 落子 → thinking → AI 应手（**2441ms ≤ 8s**，`aiClient.mode='local'`）、黑白各 1 子、候选 3 条/评估同步；另有 local 模式提示成功（推荐点合法、source=hint、按钮恢复）；无未捕获异常、无 console.error、无 http(s) 请求 | 日志 T14；`qa-e2e-file.png`、`qa-e2e-file-hint.png` |
| T15 PASS | 可访问性静态审查：26 个按钮全部有可访问名称（仅图标按钮 3 个均有 aria-label/title：关闭音效/进入全屏/关闭新局设置）；无 img；canvas `#board` 有 role=application、aria-label、tabindex=0、降级文本；11 个 svg 全部 aria-hidden 或所在控件有名称、均带 focusable="false"；3 个弹窗 role=dialog、aria-modal=true、aria-labelledby 关联非空标题、aria-describedby 关联存在元素（确认/结果描述运行时填充已实测非空）；无重复 id；lang=zh-CN；所有 button type=button；切换按钮 aria-pressed 合法；toast role=status aria-live=polite + 动态注入 polite 播报区；地标 header/main/aside 齐全；主界面 5 个 section 均有名称（弹窗内 3 个 .opt-group 见 P3-3）；标题层级 H1(sr-only) + H2「棋局脉搏」「行棋记录」+ 弹窗 H2；viewport 未禁止缩放；meta description/title 完整；CSS 含 `:focus-visible` 2px solid、`#board:focus-visible` 与 `prefers-reduced-motion: reduce` 规则；实测焦点 visible 轮廓见 T09 | 日志 T15 |
| T16 PASS | 对比度采样（首屏/对局中/新局弹窗/停一手确认/认输确认/两种结果弹窗/result-strip，共 1313 条、去重 444 条）：**确定背景 0 条不达标，禁用态 0 条**；7 条“近似低对比”均为渐变金色按钮上的深色字，属工具未解析渐变底所致 | 见下方对比度小节 |

---

## 4. 颜色对比度审查小节

- **自动采样**（`tests/qa-audit.js`）：对可见文本元素取 `computed color`，沿祖先链合成 `background-color` 至不透明层，按 WCAG 相对亮度公式计算；阈值普通文本 4.5、大字号（≥24px 或 ≥18.66px 且 ≥700）3.0。结果：确定 0 条失败、禁用态 0 条；7 条“渐变或半透明背景近似”条目（`[initial] .btn/.btn-gold “新局”`、`[midgame] .cand-key “A”`、`[result-strip] .btn/.btn-gold/.btn-sm/#btn-strip-again “再来一局”`）显示 1.07:1，是因为这些元素自身使用 `linear-gradient` 背景，采样只合成到面板深底，属**测量局限**。
- **人工复核关键配色**（sRGB 相对亮度）：

| 前景 | 背景 | 对比度 | 结论 |
|---|---|---|---|
| `--text #F2EDE2` | 面板 `#11211E` | 14.27 | 通过 |
| `--text-soft #C9D2CA` | `#11211E` | 10.76 | 通过 |
| `--muted #97A8A1` | `#11211E` / `#0A1614` | 6.69 / 7.41 | 通过 |
| `--faint-2 #8A9C95`（实际使用的弱化色） | `#11211E` | 5.77 | 通过 |
| `--gold #E3BD7A` / `--jade #7FE0C3` / `--cinnabar #E06753` | `#0B1614` | 10.38 / 11.72 / 5.47 | 通过 |
| `.btn-gold` 文字 `#1C1306` | 金字渐变两端 `#F9E5B9` / `#D2A660` | 14.79 / 8.18 | 通过 |
| `.cand-row.is-top .cand-key` 文字 `#1B1308` | 金渐变两端 `#F6DCA8` / `#B88C4A` | 13.75 / 6.03 | 通过 |
| `--faint #687A74`（CSS 已定义但全站未使用） | `#060D0C` / `#11211E` | 4.32 / 3.67 | 仅备注：若未来用于正文小字将低于 4.5，现状无影响 |

- **结论**：当前界面无实际可访问性对比度缺陷。

---

## 5. 可访问性审查要点摘录（供复核）

- **可访问名称**：26 个按钮 0 个缺名；`#board` 具备 `role="application"`、`aria-label`、`tabindex="0"` 及 canvas 后备文本；11 个装饰性 SVG 全部 `aria-hidden="true" focusable="false"`。
- **弹窗语义**：`#modal-new` / `#modal-confirm` / `#modal-result` 均为 `role="dialog" aria-modal="true"` 且关联 `aria-labelledby` / `aria-describedby`，标题与描述在打开后均为非空实测（「开启新局」「确定认输吗？」「白方胜 N 子」等）。
- **焦点管理**：新局弹窗打开聚焦 `#btn-start-game`、ESC/遮罩/取消关闭后焦点回 `#btn-new`；认输确认默认聚焦「继续对弈」、取消/ESC 后回 `#btn-resign`；结果弹窗聚焦 `#btn-again`，查看棋盘后聚焦 `#btn-strip-again`；Tab×26 / Shift+Tab×8 焦点不逃出弹窗。
- **焦点可见**：全局 `:focus { outline: none }` 之后有 `:focus-visible { outline: 2px solid #9FF0D6; outline-offset: 3px }` 覆盖，`#board:focus-visible` 为 `2px solid var(--jade)`；实测 Tab 聚焦 `#btn-influence` 时 `matches(':focus-visible')=true`、`outlineStyle=solid`、`outlineWidth=2px`、`outlineColor=rgb(159,240,214)`。键盘下棋方向键/Enter/Escape 全程可用，游标 `renderer.cursor.pos` 与 `state.keyboardPoint` 同步。
- **减少动效**：`prefers-reduced-motion: reduce` 下 `renderer._reduced=true`、无入场动画、尘粒 0、光球/光晕 `animation-name: none`、过渡时长 ≤1ms，对局功能不受影响（重载后 AI 正常先行）。
- **触摸目标（390×844）**：主界面 `#btn-new 76.3×44`、`#btn-sound 44×44`、`#btn-fullscreen 44×44`、`#btn-influence 77×44`、4 个行动按钮 `86.3×52`、`.brand 98.8×44`；新局弹窗 `.modal-close 44×44`、分段按钮 `104.7×54`、难度卡 `160×72.6`、执子按钮 `160.5×54`、取消/入座 `160×46`；全部 ≥44×44。
- **标题层级**：现有 `h1.sr-only`「弈境 · 与玄机对弈的围棋游戏」→ `h2`「棋局脉搏」「行棋记录」→ 弹窗 `h2`，层级连续（无 h3 跳级）。
- **键盘 radiogroup**：三组均支持方向键、焦点跟随选中、`aria-checked`/`.is-selected` 同步且回绕；组内循环不越出弹窗焦点陷阱。

---

## 6. 复现与可重复运行

```bash
# 1) 确保本地服务（任选其一）
python server.py --port 8765 --no-open
# 2) 运行（默认 QA_BASE=http://127.0.0.1:8765/index.html）
node tests/qa-e2e.js
# 如需指向其它端口：QA_BASE=http://127.0.0.1:8766/index.html node tests/qa-e2e.js
```

- 退出码：全部通过 `0`，任一 FAIL `1`；脚本自行启动/关闭无头 Edge（每次运行使用独立临时 profile，`localStorage` 互不污染）。
- 用例耗时参考：T01 0.4s、T02 7.5s、T03 4.7s、T04 9.6s、T05 12.2s、T06 15.4s、T07 6.7s、T08 17.4s、T09 8.4s、T10 6.3s、T11 34–45s（依对局长度）、T12 9.6s、T13 0.0s、T14 5.3s、T15–T16 0.0s。
- 截图清单（`.preview/`）：`qa-e2e-initial`、`-thinking`、`-after-ai`、`-midgame`、`-hint`、`-hint-cancel`、`-undo-after-ai`、`-undo-white`、`-pass-confirm`、`-pass-thinking`、`-modal-new`、`-modal-13`、`-modal-19`、`-13-after-ai`、`-19-after-ai`、`-19-intro`、`-persist-19`、`-keyboard-end`、`-influence`、`-reduced-motion`、`-beginner-start`、`-result`、`-result-strip`、`-after-again`、`-confirm-resign`、`-result-resign`、`-after-resign-again`、`-1366`、`-mobile-390`、`-mobile-390-modal`、`-file`、`-file-hint`（共 32 张 `qa-e2e-*.png`，另有 `qa-e2e-run.log`、`qa-e2e-results.json`；`qa-e2e-results.json` 含逐用例 fails/notes/shots/ms）。
- 测试文件规模：`tests/qa-e2e.js`（约 135KB，16 个用例 + 页面内快照/选择器助手）、`tests/qa-audit.js`（约 14KB，静态名称/弹窗语义、对比度、触摸目标、源码外链扫描、CSS 规则检查）。未修改任何产品文件（`index.html`、`css/style.css`、`js/*.js`、`server.py`、`start.bat`）。

---

## 7. 结论

- 产品在最终冻结版本下，本轮 16 个端到端/审查用例全部通过：首屏与多视口布局、真实鼠标对局主流程、提示（含取消与乱序）、悔棋（思考中 / 应手后 / 执白）、停一手（早期确认与终局）、新局设置与持久化、键盘下棋与焦点陷阱、形势/音效/减弱动效、完整 two_pass 终局数子与结果弹窗/战绩/strip、认输（取消/确认/不数子/再来一局）、`file://` 直开降级（2.4s 内 local 应手）、控制台与网络清洁、可访问性静态审查与对比度。
- 无未解决的 P0/P1/P2；仅 4 条 P3 打磨/观察项（评估条短暂陈旧、认输确认期间 AI 完成应手、弹窗 `.opt-group` 分区标签、无 skip-link/nav）及 1 条测试脚本侧说明，均不影响行棋、判负、数子、持久化或键盘/读屏可用性，供后续迭代酌情处理。

---

## 8. AI 引擎升级复验（2026-12-20 上午，追加）

- **变更范围**：
  - `js/ai.js`：玄机引擎重写 —— 征子（ladder）全局算路（含反提解征检测）、两段式候选生成（位置分+战术潜力粗筛 → 短名单征子精读）、PUCT + RAVE/AMAF + FPU、星位/挂角开局先验、征子感知的模拟逃气决策、决定性局面提前收敛；对外 API 与结果字段不变（新增 `rootStats`）。
  - `js/app.js`：AIClient 改为**多 Worker 根节点并行集成**（按 CPU 核心数最多 4 线程，不同种子独立搜索，合并根节点统计后统一选点/研判），含看门狗与 `file://`/异常降级 local；`mode/busy/cancel` 语义不变。
  - `tests/qa-e2e.js`：T02 越界检查补充跳过 `#dust` 装饰层子节点（`.dust` 为 aria-hidden、fixed、overflow:hidden 的纯装饰微尘，漂移动画有意出入视口，不影响布局与滚动；原选择器只跳过容器与 `.ambient`，遗漏其子节点，随机漂移相位下偶发误报）。
- **新增测试与棋力基准**：
  - `tests/tactics.test.js`：**8/8 通过**（征子阅读单元测试 4 项 + 搜索级追杀/弃子/逃征/不送征 4 项）。
  - `tests/strength.bench.js`（旧引擎快照 `tests/legacy-ai.js`，等时间预算自对弈）：9 路 10 局交替执子，新引擎 **8 胜 2 负（80%）**；13 路 6 局 **5 胜 1 负（83.3%）**；门槛 60% 达标。模拟吞吐与旧版持平（9 路 346 vs 353 sims/手，13 路 119 vs 117）。
- **回归结果**：`tests/engine-ai.test.js` **15/15**；`platform/tests/platform.test.js` **16/16**；`node tests/qa-e2e.js` **16/16 通过，退出码 0**（约 2 分 50 秒；本轮截图/日志/JSON 重新生成于 `.preview/`）。
- **集成证据**：T13 运行时资源含 4 个 `js/worker.js`（本机并行 4 Worker）；T04/T05/T06/T08（含 13/19 路、提示、思考中悔棋竞速、持久化）全部通过；T14 `file://` 直开仍自动降级 local（2.7s 内应手，无异常、无外链）。
- **结论**：升级后无新增 P0/P1/P2；原 P3 观察项不变。首轮 T02 失败为装饰微尘随机漂移触发的测试选择器遗漏（非产品缺陷），修正选择器后复跑通过。
