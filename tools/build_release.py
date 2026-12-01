#!/usr/bin/env python3
"""Export matched Windows/Web builds and a portable zip, with source and file hashes."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
CONQUEST_SCENE = 'scenes/conquest/conquest_main.tscn'


def sha256(path: Path) -> str:
    value = hashlib.sha256()
    with path.open('rb') as source:
        for block in iter(lambda: source.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def set_conquest_web_entry(path: Path) -> None:
    html = path.read_text(encoding='utf-8')
    match = re.search(r'^const GODOT_CONFIG = (.+);$', html, re.MULTILINE)
    if not match:
        raise SystemExit('Could not find the Godot Web export configuration.')
    config = json.loads(match[1])
    config['args'] += ['--scene', f'res://{CONQUEST_SCENE}']
    html = html[:match.start(1)] + json.dumps(config, separators=(',', ':')) + html[match.end(1):]
    html = html.replace('<html lang="en">', '<html lang="zh-CN">', 1)
    title = '大秦：2076 · 征讨世界'
    html = re.sub(r'<title>[^<]*</title>', f'<title>{title}</title>', html, count=1)
    loaded = "setStatusMode('hidden');"
    if html.count(loaded) != 1:
        raise SystemExit('Could not find the Godot Web startup completion callback.')
    html = html.replace(loaded, f'document.title = {json.dumps(title, ensure_ascii=False)};\n\t\t\t{loaded}')
    path.write_text(html, encoding='utf-8')


def build(output: Path, label: str, godot: str, web_conquest: bool = False,
          windows_conquest: bool = False) -> dict:
    head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    dirty = subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT, text=True).strip()
    if dirty:
        raise SystemExit('Commit the reviewable source before making a release.')
    if (web_conquest or windows_conquest) and not (ROOT / CONQUEST_SCENE).is_file():
        raise SystemExit('The Conquest entry scene is missing.')
    (ROOT / 'export').mkdir(exist_ok=True)
    (ROOT / 'export/.gdignore').touch()
    if output.exists():
        raise SystemExit(f'Refusing to overwrite a retained build: {output}')
    output.mkdir(parents=True)
    version = subprocess.check_output([godot, '--version'], text=True).strip()
    web = output / 'web'
    windows = output / 'windows'
    web.mkdir()
    windows.mkdir()
    web_preset = 'Web Conquest' if web_conquest else 'Web'
    for preset, target in [(web_preset, web / 'index.html'), ('Windows Desktop', windows / 'QIN2076.exe')]:
        with (output / (preset.replace(' ', '-').lower() + '-export.log')).open('w') as log:
            result = subprocess.run([godot, '--headless', '--path', str(ROOT), '--export-release', preset, str(target)],
                                    cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
        if result.returncode:
            raise SystemExit(f'{preset} export failed; preserve the log in {output}')
    if web_conquest:
        set_conquest_web_entry(web / 'index.html')
    # Browser video is a same-origin file; the native client uses packed Theora.
    if not web_conquest:
        cinema = web / 'cinema'
        for source in (ROOT / 'assets/chronicle/web').glob('*.mp4'):
            cinema.mkdir(exist_ok=True)
            shutil.copy2(source, cinema / source.name)
    exported_head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    exported_dirty = subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT, text=True).strip()
    if exported_head != head or exported_dirty:
        raise SystemExit('Source changed during export; retain these candidates and rebuild from a clean commit.')
    # This launcher opens the standalone game; the user does not need Godot/Python.
    if windows_conquest:
        (windows / 'override.cfg').write_text(
            f'[application]\nrun/main_scene="res://{CONQUEST_SCENE}"\n', encoding='utf-8')
    (windows / 'Start-Game.cmd').write_bytes(
        b'@echo off\r\ncd /d "%~dp0"\r\nstart "" "%~dp0QIN2076.exe" --rendering-method gl_compatibility\r\n')
    conquest_data = ROOT / 'data/conquest/conquest_data.json'
    conquest_notice = (
        '在标题页选“征服世界”启动前230年的离线战役。先运粮入仓，建军营训练，再进入天下布阵。\n'
        '点击选队后点击格位，也支持拖放。Q 集火，E 坚守，空格暂停或继续。征服存档独立。\n'
    ) if conquest_data.exists() else ''
    story_notice = (
        'F11 切换全屏，Esc 关闭当前面板或暂停。固定剧情、已生成配音与音乐随包提供；少量无配音台词仍有完整字幕。\n'
        '“游玩设置”可开启 AI 人物问答；默认离线，不需要填写任何密钥。联机时问题、当前台词与已查明凭据发到游戏服务，网络不可用仍可按原选项继续。\n'
        '在人物说话时按 / 可以亲自问话；检视诏令后持续按住御玺才正式下令。\n'
        '颁诏后点现场查明条件，把工匠、护卫或使者拖到地点，开始行动后推进时间看结果。\n'
        '巡防、治疫、航海和权限运行中可保留进度调整部署；执行失利后可用60石征发补救。\n'
    )
    if windows_conquest:
        conquest_notice = (
            '本包直接进入秦王政的征程。点“进入朝堂”，先调第一车粮。统一六国后，自行选择远征路线。\n'
            '按住地图空白处拖动，滚轮缩放。点击选队后点击格位，也支持拖放。Q 集火，E 坚守，空格暂停或继续，F11 切换全屏。\n'
        )
        story_notice = ''
    (windows / 'Read-Me.txt').write_text(
        f'大秦 · 2076 / {label}\n\n'
        '解压整个目录后，双击 QIN2076.exe 或 Start-Game.cmd。无需安装 Godot 或 Python。\n'
        f'{conquest_notice}{story_notice}'
        '存档、音量与演出偏好保存在本机 Godot 用户目录，删除此免安装目录不会删除进度。\n'
        '探索版与版本一使用不同的存档键；浏览器与 Windows 各保存各的进度。\n\n'
        f'源码提交：{head}\n构建引擎：Godot {version}\n'
        '本包未经代码签名。Windows 的签名提示不代表已做过你的电脑与输入法验收。\n', encoding='utf-8-sig')
    shutil.copy2(ROOT / 'LICENSE', windows / 'LICENSE.txt')
    # Fonts retain their licenses beside the portable distribution.
    for directory in ('fonts', 'conquest'):
        for license_file in (ROOT / 'assets' / directory).glob('*OFL.txt'):
            shutil.copy2(license_file, windows / license_file.name)
    info = {'schema': 1, 'label': label, 'source_head': head, 'godot_version': version,
            'channel': 'exploration', 'api_key_in_client': False,
            'native_online_default': False, 'story_source': 'data/seven_campaign.json',
            'outline_commit': json.loads((ROOT / 'data/seven_campaign.json').read_text())['outline_commit'],
            'entry_scene': re.search(r'^run/main_scene="res://([^"]+)"', (ROOT / 'project.godot').read_text(), re.M)[1],
            'presentation_source': ('data/transformation_requirements.json' if 'imperial_transformation' in (ROOT / 'project.godot').read_text() else 'data/participation_direction.json'),
            'gameplay_source': ('scripts/core/transformation_operation.gd' if 'imperial_transformation' in (ROOT / 'project.godot').read_text() else 'data/expedition_play.json'),
            'runtime_video_generation': False,
            'prerecorded_video_source': 'assets/chronicle/video-provenance.json'}
    if conquest_data.exists():
        conquest = json.loads(conquest_data.read_text())
        info.update(rules_version=conquest['rules_version'], content_version=conquest['content_version'],
                    conquest_scene=CONQUEST_SCENE,
                    conquest_sources=['data/conquest/conquest_data.json', 'data/conquest/tech_data.json',
                                      'data/conquest/events_data.json', 'scripts/conquest/conquest_core.gd',
                                      'scripts/conquest/conquest_lessons.gd', 'scripts/conquest/conquest_realm.gd'])
    web_info = {**info, 'entry_scene': CONQUEST_SCENE} if web_conquest else info
    windows_info = {**info, 'entry_scene': CONQUEST_SCENE} if windows_conquest else info
    (web / 'build.json').write_text(json.dumps(web_info, ensure_ascii=False, indent=2) + '\n')
    windows_metadata = 'BUILD.json' if conquest_data.exists() else 'build.json'
    (windows / windows_metadata).write_text(json.dumps(windows_info, ensure_ascii=False, indent=2) + '\n')
    windows_files = {str(p.relative_to(windows)): {'bytes': p.stat().st_size, 'sha256': sha256(p)}
                     for p in sorted(windows.rglob('*')) if p.is_file()}
    (windows / 'SHA256SUMS.txt').write_text(''.join(f"{v['sha256']}  {name}\n" for name, v in windows_files.items()))
    archive = output / f'QIN2076-{label}-{head[:7]}-Windows-x64.zip'
    with zipfile.ZipFile(archive, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for path in sorted(windows.iterdir()):
            bundle.write(path, arcname='QIN2076/' + path.name)
    with zipfile.ZipFile(archive) as bundle:
        broken = bundle.testzip()
        if broken:
            raise SystemExit('Portable archive CRC check failed: ' + broken)
    manifest = {**windows_info, 'web_entry_scene': web_info['entry_scene'], 'windows_files': windows_files,
                'web_files': {str(p.relative_to(web)): {'bytes': p.stat().st_size, 'sha256': sha256(p)}
                              for p in sorted(web.rglob('*')) if p.is_file()},
                'portable_zip': {'name': archive.name, 'bytes': archive.stat().st_size, 'sha256': sha256(archive)},
                'windows_hardware_acceptance': 'requires separate actual target evidence'}
    (output / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({'source_head': head, 'windows_zip': str(archive), 'web': str(web),
                      'sha256': manifest['portable_zip']['sha256']}, ensure_ascii=False))
    return manifest


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--label', required=True)
    parser.add_argument('--godot', default=os.environ.get('GODOT_EXE', 'godot'))
    parser.add_argument('--web-conquest', action='store_true', help='Start the Web export at the Conquest menu.')
    parser.add_argument('--conquest', action='store_true', help='Start both platforms at the Conquest menu.')
    options = parser.parse_args()
    if any(ch not in 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-' for ch in options.label):
        parser.error('Use an ASCII version label, for example presence-preview-1.')
    build(options.output.resolve(), options.label, options.godot,
          web_conquest=options.web_conquest or options.conquest, windows_conquest=options.conquest)
