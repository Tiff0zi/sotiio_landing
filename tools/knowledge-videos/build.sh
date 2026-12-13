#!/bin/bash
set -euo pipefail

video_tools_dir="$(cd -- "$(dirname -- "$0")" && pwd)"
site_root="$(cd "$video_tools_dir/../.." && pwd)"
video_target="${1:-all}"
video_output="${2:-$site_root/assets/knowledge-videos}"

case "$video_target" in
  all|ordinary|mindmap|sotiio) ;;
  *) echo "Usage: bash tools/knowledge-videos/build.sh [all|ordinary|mindmap|sotiio] [output-directory]" >&2; exit 2 ;;
esac

if [[ "$(uname -s)" != Darwin ]]; then
  echo "Video rendering requires macOS with Metal and the Xcode Command Line Tools." >&2
  exit 1
fi
command -v swiftc >/dev/null
mkdir -p "$video_output"
video_output="$(cd "$video_output" && pwd)"
cd "$site_root"
video_cache="$site_root/.build/knowledge-videos"
mkdir -p "$video_cache/module-cache"

render_video() {
  local video_name="$1"
  local video_job="$video_cache/$video_name"
  mkdir -p "$video_job"
  swiftc -O -swift-version 5 -module-cache-path "$video_cache/module-cache" \
    "$video_tools_dir/$video_name.swift" -o "$video_job/render"
  "$video_job/render" "$video_job/$video_name.mp4"
  "$video_job/render" "$video_job/$video_name-mobile.mp4" --mobile
  cp "$video_job/$video_name.mp4" "$video_output/$video_name.mp4"
  cp "$video_job/$video_name-mobile.mp4" "$video_output/$video_name-mobile.mp4"
  cp "$video_job/$video_name.jpg" "$video_output/$video_name.jpg"
}

if [[ "$video_target" == all ]]; then
  render_video ordinary
  render_video mindmap
  render_video sotiio
else
  render_video "$video_target"
fi
echo "Video assets saved to: $video_output"
