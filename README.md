# 《大秦：2076》· 征讨世界

> 望秦社 · 2026 开源游戏开发大赛（OSGJ） · 主题「守·望」

从公元前 230 年的东出前营开始，点选田地派车运粮，建设军营并训练部队，再从天下地图攻取据点。战斗由兵种、前后排和军令决定。将攻取的地方接入粮路，才能用它们的物资支撑下一战。

专用 Web 试玩打开即进入征讨世界。营地里点击农庄、军营等场景物件查看可执行的动作。战役包含六国 12 场和世界篇 18 场。 [实施规格](docs/CONQUEST_SPEC.md)

## 七关剧情资料

当前探索版把七关做成不同的实际行动：运输、巡防、议价、治疫、结盟、航海和权限治理。未来视界只能分析已知输入；玩家需要查明现场、拖动人手部署，再推进时间，看到粮车、设施、签约和权限链的变化。已经建立的签收、商路与清水制度，会改变后关的可行办法。完整要求与实施对照见[整体体验计划](docs/IMPERIAL_TRANSFORMATION_PLAN.md)和[逐项对照](data/transformation_requirements.json)。

你是拥有 2076 未来视界的秦始皇。亲自质询群臣、查验凭据、当堂拆穿谎言，再落玺让命令成为现场。

七关故事按[七关策划大纲](docs/daqin_2076_game_design_outline.md)依次推进：西域与中亚 → 北方草原 → 西亚与北非 → 南亚与大洋 → 欧罗巴 → 美洲 → 悖论核心。通过一关，沙盘插上玄旗，下一块大陆才会开放。

完整朝堂镜头、人物配音、已生成短片与实际3D沙盘共同呈现；不是把半身照片拼进桌面。服饰和跨时代人物属于原作者的架空历史，不宣称严格重演史实。沿用两首既有 Suno 配乐，音乐入口可单独试听与调整音量；浏览器长配乐由媒体流播放，避免连续切场重复复制整首音频。

## 怎么玩

1. 从沙盘进入当前战区，看完或跳过开场，进入奏对。
2. 点击追问或按 `/` 亲自问话；人物呈上凭据后，必须亲自展开、确认，才算实际查明。每关可使用一次 2076 视界。
3. 证据足够时举证对质。继续查证，或请合适的随行名臣助攻，解锁金色破局诏令。
4. 展诏比较四条道路，先检视，再按住御玺约 0.9 秒颁布。短按、松开或失焦会取消，刷新不会替你下令。
5. 颁诏后进入真实执行现场：点地点观察，将工匠、护卫或使者拖到地点，也可点击部署；用“部署细节”调整合同、载重等条件。2076可比较部署，但不代替执行。
6. 开始行动并推进时间。巡防、治疫、航海可保留损失调整下一段部署；失利后补救消耗60石。只有真正成功才可带回新能力，终局必须验证撤回链。
7. 回天下后继续远征或招贤。前五关各有两轮招贤问答；第二关起可带一位已入幕名臣。条件满足时，蓬莱、大泽乡与南极插曲会在沙盘显现。

最终按真实选择与阵容结算五种终局，并揭示此前隐藏的民心曲线、命令记录和角色列传。完整实现与边界见[七关玩法说明](docs/SEVEN_CAMPAIGN.md)。3–5 分钟每关、招贤 1.5–2 分钟仍是待真人验证的目标，不由自动化操作推定。

## 征讨世界操作

征服世界的 Web 试玩打开即进入模式菜单。通用发行包从标题页点击 **征服世界** 进入。新征程从公元前 230 年的东出前营开始。沿营地中央的目标依次运粮、建设军营、训练第三队，再到天下选择前哨。战前可以拖放或点选编队，交战后以 Q 集火、E 坚守、空格暂停和继续。战后接入领地，才能建立持续回流。

征服战役有六国十二场和六个世界战区十八场。船坞、海外仓、远洋研究和试航共同开启跨洋新洲。模式独立保存进度，Windows 与浏览器各有本地存档。核心玩法可离线运行。

[实施规格](docs/CONQUEST_SPEC.md)

## 浏览器与 Windows

通用 Web 和 Windows 发行包从 `scenes/imperial_transformation.tscn` 的标题页进入，两端共用剧情数据与固定素材。Windows 发行包解压后双击 `QIN2076.exe`，无需安装 Godot 或 Python。`F11` 切换全屏，`Esc` 收起面板或暂停，音乐与演出偏好在设置中调整。

固定流程、选项和随包配音可离线游玩。自由问答由 MiniMax 扮演当前人物，网络失败时明确提示并保留本地选项；AI 不执行诏令、不生成证据。密钥只在服务端。Windows 默认关闭联网问答，可在设置中开启。七关进度、音量和演出偏好独立保存；两端各保存在本机，不自动同步。

开发环境使用 Godot **4.5.1**，打开 `project.godot` 按 `F5`。Windows 源码运行可双击 `run_game.cmd` 并配置 Godot。导出匹配的两端发行包：

```bash
python3 tools/build_release.py --output export/transformation-preview --label transformation-preview
```

征服世界专用试玩在导出命令后加 `--web-conquest`，浏览器直接显示征服世界菜单。Windows 包从通用标题页进入。

发行工具要求工作区干净，会记录源码提交、引擎版本、文件指纹与 Windows ZIP 校验。构建成功不代替目标平台体验验收。

此前军令的旅程保留在 `scenes/living_chronicle.tscn`。原亲征入口保留在 `scenes/imperial_expedition.tscn`，御前回声入口保留在 `scenes/imperial_participation.tscn`，原七关入口保留在 `scenes/seven_campaign.tscn`。用户认可的 V1 保留在 `v1.0.0`。此前四幕演出、军粮首章和卡牌场景仍保留在 `scenes/court_presence.tscn`、`scenes/imperial_chapter.tscn`、`scenes/main.tscn`，不作为新七关主线的完成证据；旧版本存档不迁入七关进度。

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

## 行为验收

```bash
godot --headless --path . -s res://tests/run_transformation_tests.gd
godot --headless --path . -s res://tests/run_transformation_ui_tests.gd
godot --headless --path . -s res://tests/run_seven_campaign_tests.gd
godot --headless --path . -s res://tests/run_seven_ui_tests.gd
python3 -m unittest discover -s tests -p test_seven_dialogue.py
```

规则检查与实际浏览器操作分别记录。导出 Windows 后还需要原生界面、保存、输入与音频检查；兼容层运行不等于真实 Windows 电脑验收。

## 许可与素材来源

项目代码采用 [MIT](LICENSE)。随包Noto字体继续遵守各自的SIL OFL许可证；AI生成图片、人物配音与既有素材的来源和使用记录见 [docs/AI_LOG.md](docs/AI_LOG.md)、[图片来源](assets/cinematic/provenance.json) 、[语音来源](assets/voices/provenance.json) 和 [七关新素材](assets/seven/provenance.json)。MIT声明不改变另行标明的第三方许可。
