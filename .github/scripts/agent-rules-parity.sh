#!/usr/bin/env bash
#
# 規則ファイル（.claude/rules/*.md）と、Copilot CLI の入口（.github/instructions/*.instructions.md・
# .github/copilot-instructions.md）が対応しているかを検査する（Issue #276）。
#
# なぜ要るか: 規則の正本は .claude/rules/ で、Claude Code は front matter の paths に合うファイルを
# 読んだときに読み込む。Copilot CLI は .claude/rules/ を自動では読まないので、パス別の規則は
# .github/instructions/ の applyTo で、常時の規則は copilot-instructions.md の @ で届ける（Issue #275）。
# 規則ファイルを足す・paths を変えるときに入口を直し忘れると、片方のエージェントだけに規則が
# 効かない。気づく仕組みが無いので、構造のずれを機械で見つける。
#
# 見るもの（規則ファイルの front matter の paths の有無で分ける）:
#   1. paths を持つ規則 X.md には、X.instructions.md がちょうど 1 つ対応する。規則の無い入口、
#      paths を持たない規則に重ねた入口は落とす（常時の規則に入口を重ねると、二重に載る）。
#   2. paths の集合と、applyTo をカンマで分けた集合が、順序を問わず一致する。
#   3. 入口の本文（front matter の後）が、.claude/rules/X.md を含む。
#   4. paths を持たない規則 Y.md は、copilot-instructions.md に @../.claude/rules/Y.md だけの行がある。
# 読めない形（paths のインライン配列、項目の無い paths、applyTo の無い入口、閉じていない front matter、
# 空の glob）は、通さずに落とす。検査が静かに壊れて何でも通す状態を避けるため。
# 見ないもの: 規則ファイルの本文、glob の意味（パスに実際に合うか）。
#
# 使い方: ./.github/scripts/agent-rules-parity.sh [ROOT]
#   ROOT の既定はリポジトリのルート。ROOT/.claude/rules/ と ROOT/.github/ を読む。
# 終了コード: 0 すべて一致 / 1 食い違いあり / 2 ROOT/.claude/rules/ が無い
# 出力: 食い違いは標準エラーに `NG: <ROOT からの相対パス>: <理由>` で出す。規則の本文は出さない。

set -uo pipefail

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
RULES="$ROOT/.claude/rules"
INSTR="$ROOT/.github/instructions"
COPILOT="$ROOT/.github/copilot-instructions.md"

if [[ ! -d "$RULES" ]]; then
  echo "規則のディレクトリが無い: $RULES" >&2
  exit 2
fi

FAIL=0
ng() {
  echo "NG: $1: $2" >&2
  FAIL=1
}

# 文書を front matter（先頭行が --- のとき、次の --- まで）と本文に分ける。
#   FM_STATE: none（front matter なし）/ ok / unclosed（閉じていない）
#   FM: front matter の行の配列    BODY: 本文（front matter の後）
split_doc() {
  FM_STATE=none
  FM=()
  BODY=""
  local lines=() l i close=-1
  while IFS= read -r l || [[ -n "$l" ]]; do
    lines+=("${l%$'\r'}")
  done < "$1"
  if [[ ${#lines[@]} -gt 0 && "${lines[0]}" =~ ^---[[:space:]]*$ ]]; then
    FM_STATE=unclosed
    for ((i = 1; i < ${#lines[@]}; i++)); do
      if [[ "${lines[i]}" =~ ^---[[:space:]]*$ ]]; then
        FM_STATE=ok
        close=$i
        break
      fi
      FM+=("${lines[i]}")
    done
    if [[ "$close" -ge 0 ]]; then
      for ((i = close + 1; i < ${#lines[@]}; i++)); do BODY+="${lines[i]}"$'\n'; done
    fi
  else
    for ((i = 0; i < ${#lines[@]}; i++)); do BODY+="${lines[i]}"$'\n'; done
  fi
}

# 前後の空白と、全体を囲む引用符（" か '）を外す。
unquote() {
  local v="$1"
  v="${v#"${v%%[![:space:]]*}"}"
  v="${v%"${v##*[![:space:]]}"}"
  if [[ "$v" =~ ^\"(.*)\"$ || "$v" =~ ^\'(.*)\'$ ]]; then v="${BASH_REMATCH[1]}"; fi
  printf '%s' "$v"
}

# FM から paths を読む。PATHS_STATE: absent / ok / bad。PATHS: 項目の配列。
read_paths() {
  PATHS_STATE=absent
  PATHS=()
  local i n=${#FM[@]} rest item
  for ((i = 0; i < n; i++)); do
    if [[ "${FM[i]}" =~ ^paths:[[:space:]]*(.*)$ ]]; then
      rest="${BASH_REMATCH[1]}"
      if [[ -n "$rest" ]]; then PATHS_STATE=bad; return; fi # インライン配列などは読まない
      for ((i = i + 1; i < n; i++)); do
        if [[ "${FM[i]}" =~ ^[[:space:]]+-[[:space:]]+(.+)$ ]]; then
          item="$(unquote "${BASH_REMATCH[1]}")"
          if [[ -z "$item" ]]; then PATHS_STATE=bad; return; fi
          PATHS+=("$item")
        else
          break
        fi
      done
      if [[ ${#PATHS[@]} -eq 0 ]]; then PATHS_STATE=bad; else PATHS_STATE=ok; fi
      return
    fi
  done
}

# FM から applyTo を読む。APPLY_STATE: absent / ok / bad。APPLY: カンマで分けた glob の配列。
read_applyto() {
  APPLY_STATE=absent
  APPLY=()
  local line raw piece parts
  for line in "${FM[@]+"${FM[@]}"}"; do
    if [[ "$line" =~ ^applyTo:[[:space:]]*(.*)$ ]]; then
      raw="$(unquote "${BASH_REMATCH[1]}")"
      # 先頭・末尾のカンマは空の glob を含むので読めない形にする（read -a は末尾の空を落とすため）。
      if [[ -z "$raw" || "$raw" == ,* || "$raw" == *, ]]; then APPLY_STATE=bad; return; fi
      # glob（**）をパス展開しないよう、分割は read -a で行う（for ... in $raw は展開してしまう）。
      IFS=',' read -ra parts <<< "$raw"
      for piece in "${parts[@]}"; do
        piece="$(unquote "$piece")"
        if [[ -z "$piece" ]]; then APPLY_STATE=bad; return; fi
        APPLY+=("$piece")
      done
      APPLY_STATE=ok
      return
    fi
  done
}

# 配列の要素を、重複を除いて整列し、1 行に連ねる（集合の比較用）。
as_set() {
  printf '%s\n' "$@" | LC_ALL=C sort -u | tr '\n' ' '
}

shopt -s nullglob

WITH_PATHS=" " # paths を持つ規則の名前（前後と間を空白で囲む）
ALWAYS=" "     # paths を持たない規則の名前
BAD=" "        # 読めなかった規則の名前

# --- 規則ファイル ---
for rule in "$RULES"/*.md; do
  name="$(basename "$rule" .md)"
  rel=".claude/rules/$name.md"
  split_doc "$rule"
  if [[ "$FM_STATE" == "unclosed" ]]; then
    ng "$rel" "front matter が閉じていない（--- が無い）"
    BAD+="$name "
    continue
  fi
  read_paths
  case "$PATHS_STATE" in
    absent)
      ALWAYS+="$name "
      ;;
    bad)
      ng "$rel" "paths を読めない（paths: の下に「  - \"glob\"」の形で項目を並べる）"
      BAD+="$name "
      ;;
    ok)
      WITH_PATHS+="$name "
      entry="$INSTR/$name.instructions.md"
      erel=".github/instructions/$name.instructions.md"
      if [[ ! -f "$entry" ]]; then
        ng "$rel" "paths を持つが、入口 $erel が無い"
        continue
      fi
      split_doc "$entry"
      if [[ "$FM_STATE" != "ok" ]]; then
        ng "$erel" "front matter が無い、または閉じていない"
        continue
      fi
      read_applyto
      if [[ "$APPLY_STATE" != "ok" ]]; then
        ng "$erel" "applyTo を読めない（applyTo: \"glob,glob\" の形で書く。空の glob は不可）"
        continue
      fi
      if [[ "$(as_set "${PATHS[@]}")" != "$(as_set "${APPLY[@]}")" ]]; then
        ng "$erel" "applyTo が $rel の paths と一致しない（paths ${#PATHS[@]} 個、applyTo ${#APPLY[@]} 個）"
      fi
      if [[ "$BODY" != *".claude/rules/$name.md"* ]]; then
        ng "$erel" "本文が $rel を指していない"
      fi
      ;;
  esac
done

# --- 規則ファイルの無い入口、常時の規則に重ねた入口 ---
for entry in "$INSTR"/*.instructions.md; do
  stem="$(basename "$entry" .instructions.md)"
  erel=".github/instructions/$stem.instructions.md"
  if [[ "$WITH_PATHS" == *" $stem "* || "$BAD" == *" $stem "* ]]; then
    continue
  elif [[ "$ALWAYS" == *" $stem "* ]]; then
    ng "$erel" ".claude/rules/$stem.md は paths を持たない常時の規則なので、入口を重ねない（二重に載る）"
  else
    ng "$erel" "対応する規則 .claude/rules/$stem.md が無い"
  fi
done

# --- 常時の規則の取り込み ---
for name in $ALWAYS; do
  want="@../.claude/rules/$name.md"
  found=0
  if [[ -f "$COPILOT" ]]; then
    while IFS= read -r l || [[ -n "$l" ]]; do
      l="${l%$'\r'}"
      l="${l#"${l%%[![:space:]]*}"}"
      l="${l%"${l##*[![:space:]]}"}"
      if [[ "$l" == "$want" ]]; then found=1; break; fi
    done < "$COPILOT"
  fi
  if [[ "$found" -eq 0 ]]; then
    ng ".github/copilot-instructions.md" "paths を持たない規則 .claude/rules/$name.md を、行 $want で取り込んでいない"
  fi
done

exit "$FAIL"
