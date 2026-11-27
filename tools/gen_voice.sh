#!/usr/bin/env bash
# Generate the spoken prompts offline. Writes Resources/Sounds/vo_<name>.wav
# (22.05 kHz mono 16-bit, silence trimmed, loudness matched). See tools/voice_synth.py.
#
# Usage: tools/gen_voice.sh            -> regenerate every group in tools/voice/
#        tools/gen_voice.sh snow fish  -> regenerate only those groups
#        tools/gen_voice.sh path/to/lines.txt   (a line file outside tools/voice)
#        tools/gen_voice.sh play       -> every group in tools/voice/play/ (Ember Play app)
#        tools/gen_voice.sh play/menu  -> one Ember Play group
# Groups under tools/voice/play/ write to play/Resources/Sounds; all others to Resources/Sounds.
#
# Lines are name|text, optionally name|text|speed=0.8,pitch=1.03,gap=0.4 for one line.
# Pronunciation fixes go in tools/voice_lexicon.txt.
#
# Pick the voice with VOICE=engine:voice (or change the default below):
#   VOICE=kokoro:af_heart            Kokoro-82M, warm US female (default)
#   VOICE=kokoro:af_bella            Kokoro-82M, brighter US female
#   VOICE=piper:en_US-amy-medium     Piper (the original voice)
#   VOICE=chatterbox                 Chatterbox (slow on CPU; VOICE=chatterbox:ref.wav clones)
# OUT=dir writes everything to that folder instead (overrides the per-app default).
# Engines and models are cached in ~/.cache/ember-games/<engine>.
set -euo pipefail
cd "$(dirname "$0")/.."
VOICE=${VOICE:-kokoro:af_heart}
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

# Collect line files per output folder: tools/voice/play/* -> play/Resources/Sounds, the rest -> Resources/Sounds.
main_files=(); play_files=()
add() {
	case $1 in
	play) play_files+=(tools/voice/play/*.txt) ;;
	play/*) play_files+=("tools/voice/$1.txt") ;;
	tools/voice/play/*) play_files+=("$1") ;;
	*) [[ -f $1 ]] && main_files+=("$1") || main_files+=("tools/voice/$1.txt") ;;
	esac
}
if [[ $# -eq 0 ]]; then
	main_files=(tools/voice/*.txt)
else
	for g in "$@"; do add "$g"; done
fi
synth() { # out files...
	local out=${OUT:-$1}; shift
	for f in "$@"; do cat "$f"; echo; done | "$py" tools/voice_synth.py --engine "$engine" --voice "$voice" --out "$out" \
		--lexicon tools/voice_lexicon.txt 2> >(grep -v -i -E 'warn|deprecat|super\(\)|^\s*$' >&2)
}
[[ ${#main_files[@]} -eq 0 ]] || synth Resources/Sounds "${main_files[@]}"
[[ ${#play_files[@]} -eq 0 ]] || synth play/Resources/Sounds "${play_files[@]}"
