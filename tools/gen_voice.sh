#!/usr/bin/env bash
# Generate the spoken prompts offline. Writes Resources/Sounds/vo_<name>.wav
# (22.05 kHz mono 16-bit, silence trimmed, loudness matched). See tools/voice_synth.py.
#
# Usage: tools/gen_voice.sh            -> regenerate every group in tools/voice/
#        tools/gen_voice.sh snow fish  -> regenerate only those groups
#        tools/gen_voice.sh path/to/lines.txt   (a line file outside tools/voice)
#
# Lines are name|text, optionally name|text|speed=0.8,pitch=1.03,gap=0.4 for one line.
# Pronunciation fixes go in tools/voice_lexicon.txt.
#
# Pick the voice with VOICE=engine:voice (or change the default below):
#   VOICE=kokoro:af_heart            Kokoro-82M, warm US female (default)
#   VOICE=kokoro:af_bella            Kokoro-82M, brighter US female
#   VOICE=piper:en_US-amy-medium     Piper (the original voice)
#   VOICE=chatterbox                 Chatterbox (slow on CPU; VOICE=chatterbox:ref.wav clones)
# OUT=dir writes somewhere other than Resources/Sounds.
# Engines and models are cached in ~/.cache/ember-games/<engine>.
set -euo pipefail
cd "$(dirname "$0")/.."
VOICE=${VOICE:-kokoro:af_heart}
OUT=${OUT:-Resources/Sounds}
engine=${VOICE%%:*}
voice=$([[ $VOICE == *:* ]] && echo "${VOICE#*:}" || true)
export VOICE_CACHE="$HOME/.cache/ember-games/$engine"
py="$VOICE_CACHE/.venv/bin/python"
torch_cpu=(--index-url https://download.pytorch.org/whl/cpu --extra-index-url https://pypi.org/simple
	--index-strategy unsafe-best-match)

mkdir -p "$VOICE_CACHE"
if [[ ! -x $py ]]; then
	echo "Installing $engine into $VOICE_CACHE (one-time)..."
	case $engine in
	piper) uv venv -q -p 3.12 "$VOICE_CACHE/.venv" && uv pip install -q -p "$py" piper-tts ;;
	kokoro) uv venv -q -p 3.12 "$VOICE_CACHE/.venv" && uv pip install -q -p "$py" "${torch_cpu[@]}" torch "kokoro>=0.9" ;;
	chatterbox) uv venv -q -p 3.11 "$VOICE_CACHE/.venv" && uv pip install -q -p "$py" "${torch_cpu[@]}" chatterbox-tts ;;
	*) echo "unknown engine: $engine" >&2; exit 1 ;;
	esac
fi
if [[ $engine == piper ]]; then
	voice=${voice:-en_US-amy-medium}
	[[ -f "$VOICE_CACHE/$voice.onnx" ]] || (cd "$VOICE_CACHE" && .venv/bin/python -m piper.download_voices "$voice")
fi

files=()
if [[ $# -eq 0 ]]; then
	files=(tools/voice/*.txt)
else
	for g in "$@"; do [[ -f $g ]] && files+=("$g") || files+=("tools/voice/$g.txt"); done
fi
for f in "${files[@]}"; do cat "$f"; echo; done | "$py" tools/voice_synth.py --engine "$engine" --voice "$voice" --out "$OUT" \
	--lexicon tools/voice_lexicon.txt 2> >(grep -v -i -E 'warn|deprecat|super\(\)|^\s*$' >&2)
