#!/usr/bin/env bash
# Claude Code status line: two lines of coloured text for a light terminal
# theme, read from the JSON Claude Code passes on stdin (needs jq; git for the
# branch).
#
#   line 1:  ~/projects/web-app  ⎇ main •  ·  Opus 5.5  ●●●●○ xhigh
#   line 2:  ╰ $2.10  ·  5h ━━──────  11%  ↻ 4h 50m  ·  7d ━━━━━━╸─  84%  ↻ 3d 13h
#   line 3:  >>auto mode on                  (rendered by Claude Code itself)
#
# Line 1: the folder (parents lighter, folded to "…" past two), the git
# branch with • for uncommitted changes, the model and the effort level.
# Line 2: the session's cost and the 5-hour and 7-day usage limits, each
# with when it resets.
#
# Colour on the text only, never a background: each item has its own deep
# tone, with a lighter shade of it for what is secondary. The limits are
# green, then amber from 50% used, red from 80%.

input=$(cat)

IFS=$'\x1f' read -r cwd model effort sess_usd h5_pct h5_rst wk_pct wk_rst < <(
  printf '%s' "$input" | jq -r '
    [
      (.workspace.current_dir // .cwd // ""),
      (.model.display_name // ""),
      (.effort.level // ""),
      (.cost.total_cost_usd // ""),
      (.rate_limits.five_hour.used_percentage // ""),
      (.rate_limits.five_hour.resets_at // ""),
      (.rate_limits.seven_day.used_percentage // ""),
      (.rate_limits.seven_day.resets_at // "")
    ] | map(tostring) | join("\u001f")
  '
)
[ -z "$cwd" ] && cwd="$(pwd)"

# ----- palette (256 colours, for a light background) -------------------

fg() { printf '\033[38;5;%sm' "$1"; }
OFF=$'\033[0m' BOLD=$'\033[1m'

FOLDER=$(fg 25)   PARENT=$(fg 67)     # blue, slate
BRANCH=$(fg 97)   BRANCH_MARK=$(fg 140) DIRTY=$(fg 172)   # violet, lilac, amber
MODEL=$(fg 30)                        # teal
EFF_ON=$(fg 168)  EFF_OFF=$(fg 224)  EFF_TXT=$(fg 132)  # rose
COST=$(fg 136)                        # gold
MUTED=$(fg 245)   FAINT=$(fg 250)  TRACK=$(fg 253)

SEP="  ${FAINT}·${OFF}  "

# ----- helpers ---------------------------------------------------------

# Cap colours by use: "LINE FIGURE" — a softer tone for the gauge, a deeper
# one for the percentage.
cap_colours() {
  if   (( $1 >= 80 )); then echo "167 160"
  elif (( $1 >= 50 )); then echo "214 172"
  else                      echo "71 29"
  fi
}

# gauge PCT WIDTH COLOUR — a thin line filled to PCT in half cells.
gauge() {
  local w=$2 i out
  local h=$(( ($1 * w * 2 + 50) / 100 ))
  (( $1 > 0 && h == 0 )) && h=1
  (( h > w * 2 )) && h=$(( w * 2 ))
  local full=$(( h / 2 ))
  out=$3
  for ((i = 0; i < full; i++)); do out+="━"; done
  (( h % 2 )) && { out+="╸"; (( full++ )); }
  out+=$TRACK
  for ((i = full; i < w; i++)); do out+="━"; done
  printf '%s%s' "$out" "$OFF"
}

# Time until a unix epoch: "Xd Yh", "Xh Ym", or "Nm"; "0m" once past.
countdown() {
  [ -z "$1" ] && return
  local diff=$(( $1 - $(date +%s) ))
  (( diff < 0 )) && diff=0
  local d=$(( diff / 86400 )) h=$(( diff % 86400 / 3600 )) m=$(( diff % 3600 / 60 ))
  if   (( d > 0 )); then printf '%dd %dh' "$d" "$h"
  elif (( h > 0 )); then printf '%dh %dm' "$h" "$m"
  else                   printf '%dm' "$m"
  fi
}

# One cap: "5h ━━──────  11%  ↻ 4h 50m"
cap_seg() {
  local pct line_c fig_c cd
  pct=$(printf '%.0f' "$2")
  read -r line_c fig_c <<< "$(cap_colours "$pct")"
  printf '%s%s%s %s  %s%d%%%s' "$MUTED" "$1" "$OFF" "$(gauge "$pct" 8 "$(fg "$line_c")")" \
    "$(fg "$fig_c")" "$pct" "$OFF"
  cd=$(countdown "$3")
  [ -n "$cd" ] && printf '  %s↻%s %s%s' "$FAINT" "$MUTED" "$cd" "$OFF"
}

# ----- line 1: where and branch, then model and effort -----------------

# The folder in bold, its parents lighter; more than two parents fold into "…".
path=${cwd/#$HOME/\~}
base=${path##*/} parent=""
if [ "$path" = "/" ]; then
  base="/"
elif [ "$path" != "$base" ]; then
  parent=${path%/*}                       # "" for /tmp, "~" for ~/x
  slashes=${parent//[^\/]/}
  (( ${#slashes} > 2 )) && parent="${parent%%/*}/…/${parent##*/}"
  parent+="/"
fi
line1="${PARENT}${parent}${OFF}${BOLD}${FOLDER}${base}${OFF}"

branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short -q HEAD 2>/dev/null \
      || git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
if [ -n "$branch" ]; then
  dirty=""
  [ -n "$(git -C "$cwd" --no-optional-locks status --porcelain -uno 2>/dev/null | head -1)" ] \
    && dirty=" ${DIRTY}•${OFF}"
  line1+="  ${BRANCH_MARK}⎇${OFF} ${BRANCH}${branch}${OFF}${dirty}"
fi

agent=""
[ -n "$model" ] && agent="${MODEL}${model}${OFF}"
if [ -n "$effort" ]; then
  case $effort in
    low) n=1 ;; medium) n=2 ;; high) n=3 ;; xhigh) n=4 ;; max) n=5 ;; *) n=0 ;;
  esac
  dots=""
  for ((i = 1; i <= 5; i++)); do (( i <= n )) && dots+="${EFF_ON}●" || dots+="${EFF_OFF}●"; done
  agent+="${agent:+  }${dots}${OFF} ${EFF_TXT}${effort}${OFF}"
fi
[ -n "$agent" ] && line1+="${SEP}${agent}"

# ----- line 2: cost, the two caps --------------------------------------

l2=()
[ -n "$sess_usd" ] && l2+=("$(printf '%s$%.2f%s' "$COST" "$sess_usd" "$OFF")")
[ -n "$h5_pct" ]   && l2+=("$(cap_seg 5h "$h5_pct" "$h5_rst")")
[ -n "$wk_pct" ]   && l2+=("$(cap_seg 7d "$wk_pct" "$wk_rst")")

# ----- emit ------------------------------------------------------------

printf '%s\n' "$line1"
if (( ${#l2[@]} )); then
  out="${FAINT}╰${OFF} ${l2[0]}"
  for seg in "${l2[@]:1}"; do out+="${SEP}${seg}"; done
  printf '%s\n' "$out"
fi
exit 0
