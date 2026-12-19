#!/usr/bin/env bash
# Usage: resolve.sh <milestones> <arches> [variants]
#   milestones: "latest", "previous", "beta", "150", "130-156", "148,150-152" or full versions "156.0.8078.73"
#   arches:     "x86_64,arm64"
#   variants:   "standard,desktop"; desktop only from milestone $DESKTOP_FROM
# Prints a JSON array of {version, commit, milestone, arch, variant} for the
# newest Android Stable release of each milestone; "beta" is the newest Android Beta.
set -euo pipefail

milestones=${1:?milestones}
arches=${2:-x86_64,arm64}
variants=${3:-standard}
desktop_from=${DESKTOP_FROM:-160}
IFS=',' read -ra kinds <<<"$variants"
for k in "${kinds[@]}"; do
  case ${k// /} in standard | desktop | '') ;; *) echo "unknown variant $k" >&2; exit 2 ;; esac
done

releases=$(for channel in Stable Beta; do
  curl -fsS "https://chromiumdash.appspot.com/fetch_releases?channel=$channel&platform=Android&num=1000"
done | jq -s add)
stable=$(jq 'map(select(.channel == "Stable"))' <<<"$releases")

wanted=()
IFS=',' read -ra parts <<<"$milestones"
for part in "${parts[@]}"; do
  part=${part// /}
  case $part in
    latest) wanted+=("$(jq -r 'map(.milestone) | max' <<<"$stable")") ;;
    previous) wanted+=("$(jq -r 'map(.milestone) | max - 1' <<<"$stable")") ;;
    beta) wanted+=("$(jq -r 'map(select(.channel == "Beta")) | max_by(.version | split(".") | map(tonumber)).version' <<<"$releases")") ;;
    *.*.*.*) wanted+=("$part") ;;
    *-*) for ((m = ${part%-*}; m <= ${part#*-}; m++)); do wanted+=("$m"); done ;;
    *) wanted+=("$part") ;;
  esac
done

for w in "${wanted[@]}"; do
  if [[ $w == *.*.*.* ]]; then
    jq -c --arg v "$w" 'map(select(.version == $v)) | sort_by(.channel != "Stable") | .[0] // error("no Android release \($v)")' <<<"$releases"
  else
    jq -c --argjson m "$w" '
      map(select(.milestone == $m))
      | sort_by(.version | split(".") | map(tonumber)) | last
      // error("no Android Stable release for milestone \($m)")' <<<"$stable"
  fi
done | jq -sc --arg arches "$arches" --arg variants "$variants" --argjson from "$desktop_from" '
  def list: split(",") | map(gsub(" "; "")) | map(select(. != ""));
  unique_by(.version) | [ .[] as $r | ($variants | list | .[]) as $k | ($arches | list | .[]) as $a
    | select($k == "standard" or ($k == "desktop" and $r.milestone >= $from))
    | {version: $r.version, commit: $r.hashes.chromium, milestone: $r.milestone, arch: $a, variant: $k} ]'
