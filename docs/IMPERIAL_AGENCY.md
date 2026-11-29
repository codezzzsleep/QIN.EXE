# 军令之后

这是以 `v1.0.0` 为基线的独立体验探索。默认入口为 `scenes/imperial_agency.tscn`；旧版导演入口 `scenes/cinematic_campaign.tscn` 仍可直接运行。剧情由原 `data/scenarios.json`、`data/rain_audience.json`、`data/prologue.json` 提供，本次不改写人物、事实、台词、结局或军粮规则。

盖玺后先看到你选择的军令交到信使手中，再由对应现场和原配音报告实际结果。修桥、今夜取关与交由终端调度分别进入原剧本的收益、代价和复命；先给画面短暂呼吸，再落下字幕和回报。军令交付期间不会被空格跳进下一结果，也不会在交付时提前把结果数字当作成功提示。

场景保留“你颁下的诏令”，将它与眼前的桥、谷口、民户或未签回执联系起来。结果推进按钮取自已有节点的行动语义。四幕都可打开“史册”，回看已经发生的命令、真实结果、人物记忆和粮耗；史册只读，打开时暂停、关闭时恢复原暂停状态，不执行命令、不添加事实，也不提前公开隐藏支持数。

## 与版本一分开保存

实验入口使用 `qin.agency.campaign.v2`、`qin.agency.presentation.v1`、`qin.agency.audio.v1` 和 `qin.agency.director.auto`。原生文件同样有独立名称。实验不读取版本一的存档，也不把实验进度、序章或音量写回版本一；原入口继续沿用原存储键。Web 构建需要单独目录和 URL，避免覆盖稳定试玩。

静态图片的完整提示、参考与生成来源见 `assets/agency/provenance.json`，原配音与两首 Suno 音乐继续复用，没有生成视频。图片是既定结果的演出，不承担新增模拟或历史考据。

## 验证

```sh
godot --headless --editor --path . --import
godot --headless --path . -s res://tests/run_agency_tests.gd
godot --headless --path . -s res://tests/run_presence_tests.gd
godot --headless --path . -s res://tests/run_soundtrack_tests.gd
```

需要另行在浏览器检查中文输入、语音接续、三种首令分支、史册开闭、暂停、刷新后的草案/结果与完整四幕交接。测试证明规则和操作，不证明主观沉浸感，其他平台与供应商实时可用性也需要各自证据。

## 第二阶段：御案与人物回应

`scenes/imperial_stage.tscn` 使用三枚案上简牍展示原有三策。选择会移动简牍并突出对应粮道；右侧始终列出真实耗粮、已知代价、承办人与检视状态。长按御玺才执行，移出印位、松手、切换窗口或暂停都会取消未完成按压；新的方案仍要重新检视。

皇帝已选定的关键回应先回到能看见御座与群臣的镜头，臣子随后回答。自动演出开关移入右上设置，主决策保留短暂反应停顿和“朕亲自问”的输入入口，不替玩家选择。后续九种固定结果全部使用随包配音，其中三段复用已有缓存、六段补录原文；不再依赖游玩时临时生成。原剧情与音乐保持不变。

```sh
godot --headless --path . -s res://tests/run_imperial_stage_tests.gd
```
