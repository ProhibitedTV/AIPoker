#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage="${1:-plan}"
if [[ "$stage" == plan ]]; then
  exec python3 scripts/rainline_audio.py plan
fi
shift
[[ "$stage" == sfx || "$stage" == music ]] || { echo "Use plan, sfx, or music"; exit 2; }
if [[ "$stage" == sfx ]]; then
  source_dir="${ANUBIS_SFX_HOME:-$HOME/stable-audio-3-anubis}"
  python="$source_dir/.venv/bin/python"
  cache="${HF_HUB_CACHE:-${HF_HOME:-$HOME/.cache/huggingface}/hub}"
  revision="${RAINLINE_SFX_REVISION:-}"
  if [[ -z "$revision" && -r "$cache/models--stabilityai--stable-audio-3-small-sfx/refs/main" ]]; then
    revision="$(cat "$cache/models--stabilityai--stable-audio-3-small-sfx/refs/main")"
  fi
  [[ "$revision" =~ ^[a-f0-9]{40}$ ]] || { echo "No cached revision ref; set RAINLINE_SFX_REVISION to the existing local model pin"; exit 2; }
  [[ -x "$python" ]] || { echo "Missing existing Stable Audio environment: $python"; exit 2; }
  exec "$python" scripts/rainline_audio.py sfx --upstream "$source_dir" --model-revision "$revision" "$@"
else
  music_home="${ANUBIS_MUSIC_HOME:-$HOME/AI/ACE-Step-1.5}"
  python="$music_home/.venv/bin/python"
  [[ -x "$python" ]] || { echo "Missing existing ACE-Step environment: $python"; exit 2; }
  export ANUBIS_MUSIC_HOME="$music_home"
  nightgrid="${NIGHTGRID_ROOT:-}"
  if [[ -z "$nightgrid" ]]; then
    for candidate in "$PWD/../NightGrid-Afterhours" "$HOME/NightGrid-Afterhours" "$HOME/AI/NightGrid-Afterhours"; do
      if [[ -f "$candidate/tools/audio/nightgrid_music_batch.py" ]]; then nightgrid="$candidate"; break; fi
    done
  fi
  [[ -n "$nightgrid" && -f "$nightgrid/tools/audio/nightgrid_music_batch.py" ]] || { echo "Set NIGHTGRID_ROOT to the existing NightGrid checkout"; exit 2; }
  exec "$python" scripts/rainline_audio.py music --nightgrid "$nightgrid" "$@"
fi
