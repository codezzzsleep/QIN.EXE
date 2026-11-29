# AI 与第三方素材使用声明日志（`docs/AI_LOG.md`）

> 依据 [2026 开源游戏开发大赛（OSGJ）](https://2026gamejam.osgame.org/) 合规要求，所有 AI 生成代码、文案与图像资产在此实时登记。

| 日期 | 工具/模型 | 用途分类 | 涉及文件路径 | 人工审核与修改说明 |
| :--- | :--- | :--- | :--- | :--- |
| 2026-11-29 | Codex | 音乐试听入口与可听度调整 | `scripts/ui/music_controls.gd`, `scripts/net/imperial_soundtrack.gd`, `data/music.json` | 根据用户听不出配乐的反馈，加入标题/场景可达的两首试听、持久音量与独立音乐开关，默认75%，提高混音并把对白压低改为6dB。试听暂停剧情、关闭后恢复原状态；复用既有音频，没有重新生成素材或改写故事。 |
| 2026-11-29 | OpenAI Next Suno（请求suno-v6 / chirp-v6）+ Codex | 两首游戏配乐与动态混音 | `assets/audio/score/*`, `data/music.json`, `scripts/net/imperial_soundtrack.gd` | 依用户音乐生成授权，复用同一已完成任务的两首原曲，没有重新提交生成。原始MP3留存；游戏用Vorbis转换、降低响度、两秒淡化与对白优先，来源/任务ID/指纹随素材保存。音乐不改故事及规则，不生成视频。 |
| 2026-11-29 | Codex + MiniMax-H3-Image + speech-2.8-turbo | 御前演出与皇帝回应 | `scripts/ui/cinematic_presence.gd`, `assets/presence/*`, `assets/voices/*` | 按用户要求负责feel与交互，保留他人负责的已有故事与结果。四张静态镜头、八段在用皇帝回应；配音对话自然接续、关键行动仍等待玩家，增加实物查证与长按盖玺，按实际执行切结果。图片与语音原始/失败/修订记录保留，素材含来源与指纹。未生成视频或音乐。 |
| 2026-11-29 | Codex + MiniMax-H3-Image | 第三人称朝堂与三张静态材质 | `scripts/world/palace_world.gd`, `scripts/ui/third_person_palace.gd`, `assets/palace/*`, `tests/run_palace_tests.gd` | 按用户“镜头跟着皇帝，能在场景里走动”的选择，制作真实三维行走、跟随镜头、靠近交谈和御案交互。人物/宫殿几何与动画由代码构成；三张静态材质生成记录随素材保存，原始及失败证据在仓库外。图片审阅Agent只回传文字，避免超大请求；保留既有配音、连环画与幂等结算，没有生成视频或音乐。 |
| 2026-11-22 | Gemini | 工程代码骨架 | `scripts/core/game_core.gd`, `scripts/ui/main_scene.gd`, `shaders/hologram.gdshader` | 严格依据团队策划案 v2.1 与接口规范生成，待团队在 Godot 4 中实机复核 |
| 2026-11-22 | Gemini | 配置与词库 | `data/game_data.json`, `data/lines.json`, `tests/cases.json` | 全部名臣台词均 ≤25 字，入库前须由团队成员逐条完成内容合规审核 |
| 2026-11-22 | 图像生成工具 | MVP 名臣立绘 | `assets/portraits/{zhugeliang,caocao,tanghe,huoqubing}.jpg` | 4 张 MVP 全息立绘（360×360），后续需向组委会确认 AI 图像是否计入第三方素材占比 |
| 2026-11-22 | 图像生成工具 | Sprint 名臣立绘 | `assets/portraits/{shangyang,zhangqian,libing,hanxin,wanganshi}.jpg` | 5 张扩展名臣全息立绘（360×360），至此 9 位名臣立绘全部齐备 |
| 2026-11-22 | 图像生成工具 | 场景概念与沙盘贴图 | `assets/textures/sandtable_map.jpg`, `assets/textures/concept_xianyang.jpg` | 咸阳宫概念图与 16:9 玄黑青铜世界地图顶视贴图（1280×720） |
| 2026-11-25 | Codex | 沙盘交互、军令卡与战斗反馈 | `scripts/ui/main_scene.gd`, `shaders/territory_map.gdshader` | 使用已有地图与名臣素材，在 Godot 实机验证选区、瞄准、取消和攻克反馈。 |
| 2026-11-25 | Gemini + Python 程序合成 | 原创音效与动态音轨 | `assets/audio/*.wav` | 合成 12 条零版权依赖的 PCM WAV 音效（含第三幕战鼓电子脉冲与低民心殿外起义动态音轨） |
| 2026-11-26 | Gemini + 图像生成工具 | 方案 A 2.5D 精绘桌景与 v2.6 参赛成品 | `assets/textures/{bg_xianyang_desk,card_frame_obsidian,panel_frame_bronze,ending_victory,ending_tyrant,ending_defeat}.jpg`, `assets/icons/icon_{military,livelihood,blacktech}.jpg`, `shaders/hologram_2d.gdshader`, `scenes/main.tscn`, `scripts/ui/main_scene.gd`, `export_presets.cfg` | 完成 2.5D 咸阳宫第一人称桌景、雕花扇形实体手牌、三大结局专属 CG、沙盘直点隐藏关、动态玩法音轨、发牌动画与 Windows 导出预设 |
| 2026-11-27 | Gemini + 图像生成工具 | 全 12 张跨时空外挂专属卡面与藏经阁图鉴 | `assets/cheats/*.jpg`, `data/game_data.json`, `scripts/ui/main_scene.gd` | 为全部 12 张外挂制作专属 320×320 卡面插画（全 21 张卡一卡一图），并新增「藏经阁 · 全卡牌图鉴 (C)」浏览面板 |
| 2026-11-27 | Gemini + 图像生成工具 | 七大文明建筑实景地标与聚焦勘察 | `assets/landmarks/*.jpg`, `data/game_data.json`, `scripts/ui/main_scene.gd` | 为大秦咸阳与全球 6 大洲制作 16:9 写实暗黑建筑全景图，实现沙盘微缩地标剪影、点击平滑镜头推近与实景战区勘察牌 |
| 2026-11-27 | Gemini + 图像生成工具 | v3.0 终极完整版（隐藏关/事件全实景 CG + 6 项终局成就） | `assets/hidden/*.jpg`, `assets/events/*.jpg`, `data/game_data.json`, `scripts/ui/main_scene.gd` | 补齐 3 大隐藏关发现 CG 与 4 则突发事件情境 CG（全游戏零纯文字弹窗），藏经阁新增「九州舆图」页签，终局档案新增 6 项荣誉勋章评定 |
| 2026-11-28 | Codex | Web 导出与浏览器字体适配 | `export_presets.cfg`, `run_web.sh`, `scripts/ui/main_scene.gd`, `assets/fonts/*`, `README.md` | 增加单线程 Web 导出和本地启动脚本，随包提供 Noto 中文、表情及符号字体（SIL OFL 1.1，见各字体许可证），修复跨 CanvasLayer 的弹窗字体继承；经 Chromium 浏览器验证，待团队复核。 |
| 2026-11-29 | Codex | 帝王叙事策略首章原型 | `data/imperial_chapter.json`, `scripts/core/imperial_chapter_core.gd`, `scripts/ui/imperial_chapter.gd`, `scenes/imperial_chapter.tscn`, `shaders/chapter_portrait.gdshader`, `tests/run_chapter_tests.gd` | 按团队评审方向制作三人朝议、证据交涉、组合诏令、远征与承诺回收；自由表达为本地有限解析，无在线模型调用。暂复用既有韩信、王安石、张骞立绘作为蒙恬、李斯、乌衡视觉占位，剧情为架空演绎，待团队试玩复核。 |
| 2026-11-29 | Codex | 首章引导与人物方案优化 | `scripts/core/imperial_chapter_core.gd`, `scripts/ui/imperial_chapter.gd`, `tests/run_chapter_tests.gd`, `docs/IMPERIAL_CHAPTER.md` | 区分前批粮账与当前国库，加入随证据推进的线索、三人可编辑建议、完整粮数核对和人物结局回顾；修正外交粮数与复盘，保留旧存档与幂等执行。视觉检查使用仅返回文字的独立图片审阅 Agent，完整截图与操作日志保存在仓库外。 |

| 2026-11-29 | Codex + MiniMax-H3-Image | 四幕电影舞台、静态人物与背景 | `data/scenarios.json`, `scripts/core/scenario_core.gd`, `scripts/ui/cinematic_campaign.gd`, `scripts/net/minimax_client.gd`, `tools/server/*`, `assets/cinematic/*` | 新增四幕事实/诏令/真相复盘，七张静态图片采用MiniMax-H3-Image生成，模型、原始提示与指纹见`assets/cinematic/provenance.json`；玺印为随包OFL字体绘制透明图，复用原12条音轨。用户要求优先图片，本轮未提交任何视频生成任务；生成失败与中断恢复日志保存在仓库外，未以新任务重复提交不明结果。共享模型Key只在服务器，超时/无Key可本地继续。 |
| 2026-11-29 | Codex + MiniMax speech-2.8-turbo | 四名人物语音合成与独立播放 | `assets/voices/*`, `data/voices.json`, `scripts/net/character_voice.gd`, `tools/server/speech_service.py`, `scripts/ui/cinematic_campaign.gd` | 为40段固定台词生成四种系统音色，统一响度并验证解码；人物、原台词、模型、音色、用量、来源与指纹见`assets/voices/provenance.json`。中断响应保留原始片段并仅补缺失台词，失败与不确定计费记录留在仓库外。在线自由回复通过服务端受限缓存合成；重听不重复付费，静音/取消/切幕独立控制。没有调用音乐或视频生成模型。 |
| 2026-11-29 | Codex + MiniMax-H3-Image + speech-2.8-turbo | 原创连环画序章与首个真实任务引导 | `assets/prologue/*`, `data/prologue.json`, `scripts/ui/comic_prologue.gd`, `scripts/ui/cinematic_campaign.gd`, `assets/voices/*` | 按用户关于缺少背景、玩法突兀的反馈，增加五幅可暂停/翻页/跳过/恢复的动态连环画。三张原创墨线插画和五段旁白生成身份、提示、音色与指纹随素材保存，复用现有宫殿/西域/赵明图；引导仅跟随真实已查明证据，不执行决定。没有生成视频或音乐，没有使用参考游戏的角色或画面。 |
| 2026-11-29 | Codex + MiniMax-H3-Image + speech-2.8-turbo | 雨夜对质、人物处置与可见军令后果 | `data/rain_audience.json`, `scripts/core/rain_audience_core.gd`, `scripts/ui/rain_audience.gd`, `assets/rain_audience/*`, `assets/voices/*` | 按用户以《盛世天下》为感受参考的明确开工授权，重做第一场戏。六张原创图（四张以原人物参考编辑）和27段短台词；公开核问/私下重报均能核事实，但改变人物回忆和后续呈报。修桥失先手、抢关征种粮、终端地方权限写入真实执行记录。凭据/镜头/文字从规则状态读取，盖玺一次结算。原始/失败任务与ASR留在仓库外，来源和指纹随素材；不复用参考作品素材，不生成视频或音乐。 |
