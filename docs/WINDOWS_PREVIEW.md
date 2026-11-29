# Windows 与浏览器试玩

浏览器用于随时查看同一 Godot 游戏的效果。Windows 使用同一剧情、图片、配音、音乐和交互脚本导出，交付物是免安装 ZIP；解压后直接运行 `QIN2076.exe` 或 `Start-Game.cmd`，不需要安装引擎、Python 或提供模型密钥。

Windows 默认离线，固定四幕、明确选项、取证、御玺、结局与随包配音都可用。“游玩设置”中可以开启 AI 人物问答，通过游戏服务取得受限人物回应与动态配音；服务不可用时保留原有选项与本地回复。启动不会自动调用生成服务。`F11` 切换全屏，`Esc` 退出面板或暂停，`/` 打开亲自问话。

探索版在浏览器保存到 `qin.agency.*`；原生文件使用 `agency_*.json`，与版本一分开。浏览器和 Windows 的进度各自在本机存储，不会自动同步。Windows 用户文件位于 Godot 的本机用户目录，具体路径可用 Godot 的 `OS.get_user_data_dir()` 确认；重新解压游戏不会覆盖用户进度。

## 制作对应版本

安装与引擎完全匹配的 Godot 4.5.1 Web 与 Windows x86_64 导出模板。使用官方发布档案和官方 SHA512 验证来源；不要混用其他引擎版本的模板。

```sh
godot --headless --editor --path . --import
python3 tools/build_release.py --godot godot --label desktop-preview-1 --output export/desktop-preview-1
```

脚本要求已提交的干净源码，拒绝覆盖现有构建，并导出同一提交的 Web、内嵌资源 Windows EXE、启动脚本、说明、字体许可证、版本文件、SHA256 清单和带 CRC 检查的 ZIP。`manifest.json` 绑定源码与实际产物指纹。服务端密钥、操作日志与私有记忆不进入发行包。

Windows 导出成功、PE/归档检查、Wine 兼容层运行与实际 Windows 电脑验收是不同证据。应分别记录渲染、声音、中文输入法、全屏、存档恢复和离线/联机范围；没有运行的项目不能算通过。分阶段 PR 提供对应浏览器与 Windows 下载，保留旧版构建便于比较。

## 本轮 Windows 原生验证

本轮整合 PR #14 及其前序提交，并保留本地 Windows 连接和 UTF-8 修复。验证环境为 Windows 11 x64（10.0.26300）、Godot 4.7.2 stable、Intel Iris Xe，显卡驱动 32.0.101.7084。通过 Windows 官方引擎原生运行工程；这部分证据来自实际 Windows 主机。

默认 `court_presence.tscn` 已完成资源导入及 OpenGL Compatibility 渲染启动，退出码为 0，日志没有脚本或资源错误。PR #12 阶段另通过原生渲染窗口与输入事件检查 15 项，包括序章配音播放器启动、中文文本输入、否定语句确认、御案检视、短按取消、长按盖玺与史册；该检查不等同于真人中文输入法验收。

在整合后的源码上执行以下检查，合计 162 项 Godot 断言、25 项 Python 测试通过：

| 检查 | 通过数量 | 验证范围 |
| --- | ---: | --- |
| `tests/run_court_presence_tests.gd` | 25 | 人物处置画面、反应停顿、镜头与环境声暂停、演出偏好 |
| `tests/run_desktop_tests.gd` | 12 | 原生设置、离线与联机开关、自动演出偏好、暂停恢复 |
| `tests/run_intent_tests.gd` | 21 | 否定与歧义、凭据边界、待确认命令、版本失效 |
| `tests/run_desktop_service_tests.gd` | 12 | 原生 HTTP 对话与 MP3、中文载荷、非法响应、取消、离线与连接失败回退 |
| `tests/run_scenario_tests.gd` | 92 | 四幕结局、承诺、资源、存档与防重复执行 |
| `python -m unittest discover -s tests -p 'test_*.py'` | 25 | 对话与语音服务、限流和缓存、真实 curl 的中文与 emoji UTF-8 传输 |

Godot 用例在独立验证项目及独立用户目录中执行；对话与语音传输使用本机 HTTP 测试服务，未调用付费模型。真实游戏服务仅核验 `/api/health` 返回 HTTP 200，不据此宣称模型生成始终可用。本轮没有重新制作和验收独立 Windows 发行 EXE、其他显卡与系统、真人输入法、全屏切换或真实在线模型回复。

Windows 修复包括：对话和语音的 curl 子进程显式使用 UTF-8，中文日志显式使用 UTF-8；`QIN_SERVICE_PROXY` 可为原生 HTTP 设置代理；服务地址兼容 `QIN_SERVICE_URL`，`offline` 可强制本地回退。终端地址与联机开关仍由 `GameConnection` 统一管理，客户端不包含模型密钥。
