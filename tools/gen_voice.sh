#!/usr/bin/env bash
# Generate spoken prompts offline with Piper TTS (en_US-amy-medium).
# Writes Resources/Sounds/vo_<name>.wav (22.05 kHz mono, silence trimmed).
# Piper and the voice are cached in ~/.cache/ember-games/piper.
set -euo pipefail
cd "$(dirname "$0")/.."
CACHE="$HOME/.cache/ember-games/piper"
VOICE=en_US-amy-medium
mkdir -p "$CACHE" Resources/Sounds
if [[ ! -x "$CACHE/.venv/bin/python" ]]; then
	uv venv -q -p 3.12 "$CACHE/.venv"
	uv pip install -q -p "$CACHE/.venv/bin/python" piper-tts
fi
[[ -f "$CACHE/$VOICE.onnx" ]] || (cd "$CACHE" && .venv/bin/python -m piper.download_voices "$VOICE")

# Lines live in tools/voice/<group>.txt as name|text (one group per game, plus common and menu).
# Usage: tools/gen_voice.sh            -> regenerate every group
#        tools/gen_voice.sh snow fish  -> regenerate only those groups
groups=("$@")
[[ ${#groups[@]} -eq 0 ]] && groups=($(cd tools/voice && ls *.txt | sed 's/\.txt$//'))
LINES=$(for g in "${groups[@]}"; do grep -v '^\s*#' "tools/voice/$g.txt"; done)
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
while IFS='|' read -r name text; do
	[[ -z "$name" ]] && continue
	echo "$text" | "$CACHE/.venv/bin/python" -m piper -m "$CACHE/$VOICE.onnx" \
		--length-scale 1.12 -f "$tmp/$name.wav" 2>/dev/null
	# Trim leading/trailing silence, normalize, slightly brighter pitch for a friendly tone.
	ffmpeg -loglevel error -y -i "$tmp/$name.wav" \
		-af "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,asetrate=22050*1.06,aresample=22050,atempo=0.95,loudnorm=I=-16:TP=-1.5,apad=pad_dur=0.05" \
		-ac 1 -ar 22050 -c:a pcm_s16le "Resources/Sounds/vo_$name.wav"
	echo "vo_$name.wav"
done <<<"$LINES"
