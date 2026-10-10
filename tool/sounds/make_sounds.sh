#!/bin/bash
# Builds the reminder sounds in android/app/src/main/res/raw/ (docs/SPEC.md §4,
# Sounds). They are synthesized here from sine waves, so they are ours: no
# sound pack, no licence to track. Needs ffmpeg with libvorbis.
#
#   bash tool/sounds/make_sounds.sh
#
# Each sound is mono 44.1 kHz OGG, loudness-normalised to the same level
# (EBU R128, -16 LUFS) so switching sounds does not change the volume.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=android/app/src/main/res/raw

# A note struck at time S (seconds) with frequency F: a quick attack, an
# exponential decay D, and two overtones that fade faster.
note() {
  local s=$1 f=$2 d=$3 o1=$4 o2=$5
  local t="(t-$s)"
  echo "gte(t,$s)*(1-exp(-300*$t))*exp(-$d*$t)*(sin(2*PI*$f*$t)+0.30*sin(2*PI*$f*$o1*$t)*exp(-5*$t)+0.15*sin(2*PI*$f*$o2*$t)*exp(-9*$t))"
}

# A short beep at time S: 0.11 s, a soft sine-shaped gate so it never clicks.
beep() {
  local s=$1
  echo "between(t,$s,$s+0.11)*pow(abs(sin(PI*(t-$s)/0.11)),0.5)*(sin(2*PI*1760*t)+0.3*sin(2*PI*3520*t))"
}

render() {
  local name=$1 seconds=$2 expr=$3
  local fade_at
  fade_at=$(awk "BEGIN { print $seconds - 0.3 }")
  ffmpeg -loglevel error -y \
    -f lavfi -i "aevalsrc=exprs='$expr':s=44100:d=$seconds" \
    -af "afade=t=out:st=$fade_at:d=0.3,loudnorm=I=-16:TP=-1.5:LRA=7" \
    -ar 44100 -ac 1 -c:a libvorbis -q:a 5 "$out/reminder_$name.ogg"
  echo "$out/reminder_$name.ogg"
}

# Qoʻngʻiroqcha: two bell strikes, E6 then C6 (bell-like overtones 2.76 and 5.4).
render bell 2.0 "0.35*($(note 0 1318.5 3.5 2.76 5.4)+$(note 0.38 1046.5 3 2.76 5.4))"

# Ding-dong: G5 then E5, the doorbell interval.
render chime 2.0 "0.4*($(note 0 784 2.2 2 3)+$(note 0.5 659.25 2.2 2 3))"

# Signal: three bright beeps, twice.
render beeps 1.6 "0.45*($(beep 0)+$(beep 0.18)+$(beep 0.36)+$(beep 0.85)+$(beep 1.03)+$(beep 1.21))"

# Arfa: a soft rising C major arpeggio.
render harp 2.2 "0.28*($(note 0 523.25 3 2 3)+$(note 0.11 659.25 3 2 3)+$(note 0.22 783.99 3 2 3)+$(note 0.33 1046.5 3 2 3))"
