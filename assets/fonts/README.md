# Web 字体

浏览器不能读取操作系统的中文字体，因此 Web 版使用随包字体；桌面版继续使用原有系统字体配置。

| 文件 | 上游来源 | 许可证 |
| --- | --- | --- |
| `NotoSansCJKsc-Regular.otf` | [Noto Sans CJK SC](https://github.com/notofonts/noto-cjk/blob/main/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf) | [SIL Open Font License 1.1](NotoSansCJK-OFL.txt) |
| `NotoEmoji-Variable.ttf` | [Noto Emoji](https://github.com/google/fonts/tree/main/ofl/notoemoji) | [SIL Open Font License 1.1](NotoEmoji-OFL.txt) |
| `NotoSansSymbols2-Regular.ttf` | [Noto Sans Symbols 2](https://github.com/google/fonts/tree/main/ofl/notosanssymbols2) | [SIL Open Font License 1.1](NotoSansSymbols2-OFL.txt) |

字体文件未修改。`NotoEmoji-Variable.ttf` 由上游的 `NotoEmoji[wght].ttf` 更名，作为单色表情回退字体；Noto Sans Symbols 2 补充界面符号。三份许可证也会包含在 Web 导出的资源包中。
