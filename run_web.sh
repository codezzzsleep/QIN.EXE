#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
godot_bin="${GODOT_EXE:-}"

if [[ -z "$godot_bin" ]]; then
    for candidate in godot4 godot; do
        if command -v "$candidate" >/dev/null 2>&1; then
            godot_bin="$(command -v "$candidate")"
            break
        fi
    done
fi

if [[ -z "$godot_bin" ]]; then
    printf '%s\n' '请安装 Godot 4.3+，或用 GODOT_EXE 指定引擎可执行文件。' >&2
    exit 1
fi

godot_version="$("$godot_bin" --version)"
if [[ ! "$godot_version" =~ ^4\.([0-9]+)\. ]] || (( BASH_REMATCH[1] < 3 )); then
    printf '浏览器单线程导出需要 Godot 4.3+（已验证 4.5.1），当前版本：%s\n' "$godot_version" >&2
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
    printf '%s\n' '请安装 Python 3，用于启动本地 HTTP 服务。' >&2
    exit 1
fi

output_dir="$project_dir/export/web"
mkdir -p "$output_dir"
touch "$project_dir/export/.gdignore"
"$godot_bin" --headless --editor --path "$project_dir" --import
"$godot_bin" --headless --path "$project_dir" --export-release Web "$output_dir/index.html"

printf '\n浏览器试玩：http://localhost:%s/（Ctrl+C 停止）\n' "${PORT:-8060}"
exec python3 "$project_dir/tools/server/preview_server.py" --port "${PORT:-8060}" --bind "${BIND:-127.0.0.1}" --directory "$output_dir"
