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

# name|text   (name must match what the Objective-C code passes to [EGSound say:])
LINES='
one|One!
two|Two!
three|Three!
four|Four!
five|Five!
six|Six!
seven|Seven!
eight|Eight!
nine|Nine!
ten|Ten!
yay|Yay!
great_job|Great job!
hooray|Hooray!
you_did_it|You did it!
wow|Wow!
menu_snow|Snowflakes!
menu_fish|Feed the fish!
menu_boats|Boats!
menu_animals|Animals!
snowman|Hooray! You built a snowman!
fish_red|Feed the red fish!
fish_yellow|Feed the yellow fish!
fish_green|Feed the green fish!
fish_blue|Feed the blue fish!
fish_purple|Feed the purple fish!
yum|Yum yum!
thank_you|Thank you!
boats_intro|Help the boats find their home!
toot|Toot toot!
cow|The cow says moo!
duck|The duck says quack quack!
cat|The cat says meow!
dog|The dog says woof woof!
pig|The pig says oink oink!
owl|The owl says hoo hoo!
peekaboo|Peekaboo!
'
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
