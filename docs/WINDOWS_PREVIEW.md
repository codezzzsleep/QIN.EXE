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
