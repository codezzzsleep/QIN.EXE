# 《大秦：2076》· 第一道远征诏令

> 参赛队伍：望秦社 · [2026 开源游戏开发大赛（OSGJ）](https://2026gamejam.osgame.org/) · 主题「守·望」

当前默认体验是[御前演出](docs/CINEMATIC_PRESENCE.md)：人物自然接话，你可以随时打断；亲自查验眼前的凭据，再在御案定令。首幕沿用[雨夜军报](docs/RAIN_NIGHT_AUDIENCE.md)的故事与三种真实后果。

新游戏先进入五幅带配音的连环画序章，交代秦始皇、2076视界与命令的代价，再引入赵明的第一份奏报。可暂停、翻页、跳过、重看和刷新恢复；首幕引导随真实追问推进，详见 [四幕玩法](docs/CINEMATIC_CAMPAIGN.md)。

游戏已接入两首生成配乐：序章与朝堂使用《Bronze Decree》，御案与发令使用《Imperial Decree》。点击右上方“音乐”即可单独试听两首并调节音量，设置会保存。切场和循环交叉淡化，旁白、群臣和皇帝开口时音乐自动压低；暂停和静音同时作用于音乐。原始任务与音轨指纹见 [配乐来源](assets/audio/score/provenance.json)。

## 当前分支：秦始皇的四幕御前奏对

你就是拥有2076视界的秦始皇。从玉门外的捷报、雨季里的病营，到大泽乡的沉默与终端的永久授权，四次奏对会决定谁掌握天下最后一道命令。

- **人物演出与皇帝回应**：写实静态镜头交代君臣关系；衔接对白自然接续，关键选择留给玩家。皇帝会说出选定的回应，臣子再接话；你可以暂停、重听或亲自开口。
- **奏报可以被查证**：每幕三条追问、已知案卷和一次有限扫描。人物有自己的动机，纸面上的安然不等于人心归附。
- **诏令才执行**：先展诏、选定承办与代价、检视，再盖玺。自由回复不能改写粮数与疆域，重试或刷新不会重复结算。
- **四种真正的终局**：明君、暴君、起义与终端夺舍；最后才揭示累计支持曲线和逐幕识人真相。
- **可联网，也可离线**：MiniMax只组织角色回应，共享Key留服务端。断网、无Key或超时仍可通过本地追问和明确选项完整通关。
- **进度可恢复**：逐幕扫描、案卷、已检视草案和已执行决定分开保存；标题可继续上次奏对。军粮首章和旧版卡牌仍有独立入口与存档。

完整剧本事实、四终局路线、AI边界和验收方法见 [docs/CINEMATIC_CAMPAIGN.md](docs/CINEMATIC_CAMPAIGN.md)。人物与剧情为架空演绎，6—10分钟为待真人验证的目标时长。

上一版“第一道远征诏令”保留在 `scenes/imperial_chapter.tscn`，原卡牌场景为 `scenes/main.tscn`，均可从标题进入。桌面版与浏览器版共用主分支的场景和剧情数据。

## 旧版卡牌沙盘特色

* **2.5D 咸阳宫第一人称暗黑立体桌景**：玄黑青铜世界沙盘、左侧动态民心青铜鼎火光与烛火火星、高台始皇低耐心猩红威压光晕、右侧赛博 CRT 终端实时荧光读数与鼠标微视差。
* **拟物扇形实体手牌与全类型演出**：玄黑雕花卡牌框 + 18 位全息名臣立绘 + 3 类外挂定制徽章；支持从 CRT 终端错峰发牌、悬停抬牌、动态战术瞄准弧线、弧形弹道与核聚变玉玺三重冲击波。
* **初始耐心 12 的卡牌战役**：6 大板块（基础模式总血量 359，战术模式另计）、18 位历史名臣（含彩蛋「汤和」）、12 个跨时空外挂、4 则“历史 × 科技”突发事件、3 大沙盘直点隐藏关（蓬莱仙岛 / 大泽乡暗流 / 南极时间舱）与 3 大结局专属电影 CG + S/A/B/C 史官评级档案。
* **声音作为玩法信息源**：12 条零版权依赖原创程序合成 WAV 音轨，第三幕自动切入紧凑战鼓 + 电子脉冲，民心跌破 40 时殿外起义战鼓随 `(40 - 民心)` 线性放大。

## 快速开始与快捷键

* Windows 本机直接双击 `run_game.cmd` 自动导入资源并运行（支持 `D:\Tools\Godot`、`PATH` 或 `GODOT_EXE` 环境变量）。
* 或使用 **Godot 4.2+** 打开 `project.godot` 按 `F5` 运行。
* **御前操作**：点击回应与物件，`/` 亲自开口，`Esc` 收起当前面板或暂停；`Space` 跳过衔接对白。诏令先检视，再按住盖玺约0.9秒正式颁布，松开可取消。明确选项始终由玩家决定。
* **旧版卡牌快捷键**：`1 / 2 / 3` 选用手牌 · `R` 刷新终端 · `L` 查看机要战录 · `H` 推演简则 · `Esc` 取消瞄准/关闭弹窗；点击沙盘发光点弹出就地进攻牌，双击快速出兵。

Windows 桌面版默认离线，固定剧情配音和两首音乐已随包提供。可在“游玩设置”开启 AI 人物问答，使用现有游戏服务处理自由问话与新增回复配音；无网络或服务超时时回退本地回复，仍可完成剧情。客户端不需要填写模型密钥。`F11` 可切换全屏。

部署时可用 `QIN_API_ORIGIN` 覆盖服务地址，兼容已有 `QIN_SERVICE_URL` 设置；`QIN_SERVICE_URL=offline` 可强制离线。需要代理时可设置 `QIN_SERVICE_PROXY=http://127.0.0.1:7890`。Web 版继续使用页面同源服务。Windows 打包说明见 [docs/WINDOWS_PREVIEW.md](docs/WINDOWS_PREVIEW.md)。

## 浏览器试玩（本地 Web 版）

使用 **Godot 4.3+**（已验证 4.5.1），在编辑器的 **编辑器 → 管理导出模板** 中安装与引擎版本一致的官方导出模板。

Linux / macOS 安装 Python 3 后，在项目目录运行：

```bash
./run_web.sh
```

脚本会导入资源、导出到 `export/web/` 并启动本地服务，浏览器访问 **http://localhost:8060/** 即可试玩。引擎不在 `PATH` 时可用 `GODOT_EXE=/path/to/godot ./run_web.sh` 指定；`PORT` 可更换端口。默认仅监听本机，接入 HTTPS 反向代理时可按需设置 `BIND`。

Windows 也可在 **项目 → 导出 → Web** 导出 `export/web/index.html`，随后运行 `py tools/server/preview_server.py --port 8060 --directory export/web` 并访问同一地址。Web 版使用单线程模板，无需配置跨源隔离响应头。请通过 HTTP 服务打开，不能直接双击 HTML 文件；首次加载后点击游戏画面以启用声音。

部署到公网时需要 HTTPS；Godot 会拒绝通过普通 HTTP 公网地址启动。`localhost` 的本地 HTTP 试玩不受此限制。

Web 版已打包 Noto 中文与符号字体，来源和 OFL 许可证见 [assets/fonts/README.md](assets/fonts/README.md)。

## 一键导出 Windows 参赛发行版

工程已内置 `export_presets.cfg`（`Windows Desktop x86_64`，单文件内嵌 PCK，已自动排除 `tests/` 与 `docs/`）：

1. 在 Godot 4 编辑器菜单点击 **项目 → 导出 → Windows Desktop → 导出项目**，即可生成 `export/DaQin_2076_Windows.exe`。

## 运行逻辑验收

首章的行为验收覆盖证据门槛、组合诏令、资源校验、重复执行、存档恢复、三种成功路线、补给失败、违约后果及旧版战术开场：

```bash
godot --headless --path . -s res://tests/run_chapter_tests.gd
```

新四幕规则验收：

```bash
godot --headless --path . -s res://tests/run_scenario_tests.gd
godot --headless --path . -s res://tests/run_presence_tests.gd
godot --headless --path . -s res://tests/run_palace_tests.gd
godot --headless --path . -s res://tests/run_rain_audience_tests.gd
godot --headless --path . -s res://tests/run_voice_tests.gd
godot --headless --path . -s res://tests/run_prologue_tests.gd
python3 -m unittest discover -s tests -p test_dialogue_proxy.py
python3 -m unittest discover -s tests -p test_speech_service.py
```

以下 49 条旧版用例覆盖基础模式；不能据此认为战术模式的争辩、全部羁绊和终端 Boss 已完整验收。

* **方式一（Godot 4 无头模式）**：
  ```bash
  godot --headless --path . -s res://tests/run_tests.gd
  ```
* **方式二（Python 镜像校验器，不依赖 Godot 环境）**：
  ```bash
  python3 tests/verify_logic.py
  ```

## 许可与素材来源

项目代码采用 [MIT](LICENSE)。随包Noto字体继续遵守各自的SIL OFL许可证；AI生成图片、人物配音与既有素材的来源和使用记录见 [docs/AI_LOG.md](docs/AI_LOG.md)、[图片来源](assets/cinematic/provenance.json) 和 [语音来源](assets/voices/provenance.json)。MIT声明不改变另行标明的第三方许可。
