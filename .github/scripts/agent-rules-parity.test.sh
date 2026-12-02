#!/usr/bin/env bash
#
# agent-rules-parity.sh の回帰テスト（Issue #276）。
#
# なぜ要るか: agent-rules-parity.sh は「規則ファイルを足した・paths を変えたのに、Copilot CLI の入口を
# 直し忘れた」事態を CI で止める関門である。静かに壊れて何でも通す状態になると、片方のエージェント
# だけに規則が効かない状態を見逃す。ゲートそのものにゲートが要る（guide-parity.test.sh と同じ理由）。
#
# 方式: 作業用ディレクトリに小さな規則ファイルと入口を作り、一致するときに通ること、1 箇所ずつ
# 崩すと落ちることを確かめる。
#
# 使い方: ./.github/scripts/agent-rules-parity.test.sh
# 終了コード: 0 全件パス / 1 失敗あり / 2 前提不足

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/agent-rules-parity.sh"

[[ -f "$SCRIPT" ]] || { echo "agent-rules-parity.sh が見つからない" >&2; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0

# expect <名前> <期待する終了コード> <コマンド...>
expect() {
  local name="$1" want="$2"
  shift 2
  local out got
  out="$("$@" 2>&1)"
  got=$?
  if [[ "$got" -eq "$want" ]]; then
    echo "  PASS $name"
    PASS=$((PASS + 1))
  else
    echo "  FAIL $name（終了コード $got、期待 $want）"
    echo "$out" | sed 's/^/       /'
    FAIL=$((FAIL + 1))
  fi
}

# 出力に文字列が含まれないことを確かめる（規則の本文を出さない検査）。
not_contains() {
  local needle="$1"
  shift
  local out
  out="$("$@" 2>&1)"
  if grep -qF -- "$needle" <<<"$out"; then
    echo "$out"
    return 1
  fi
  return 0
}

# 出力に文字列が含まれることを確かめる。
contains() {
  local needle="$1"
  shift
  local out
  out="$("$@" 2>&1)"
  grep -qF -- "$needle" <<<"$out"
}

# 一致している作業領域を作る。
#   a.md … paths を 2 つ持つ（入口 a.instructions.md が対応する）
#   b.md … paths を持たない常時の規則（copilot-instructions.md が @ で取り込む）
base() {
  local d="$TMP/$1"
  rm -rf "$d"
  mkdir -p "$d/.claude/rules" "$d/.github/instructions"
  printf -- '---\npaths:\n  - "x/**"\n  - "y/**"\n---\n\n# A の規則\n' > "$d/.claude/rules/a.md"
  printf -- '# B の規則\n' > "$d/.claude/rules/b.md"
  printf -- '---\napplyTo: "y/**,x/**"\n---\n\n`x/` か `y/` を扱う前に、`.claude/rules/a.md` を読むこと。\n' > "$d/.github/instructions/a.instructions.md"
  printf -- '# 補足\n\n@../.claude/rules/b.md\n\n- 補足\n' > "$d/.github/copilot-instructions.md"
  echo "$d"
}

# put <作業領域> <相対パス> <書式>（printf に渡す。既存のファイルを置き換える）
put() {
  mkdir -p "$(dirname "$1/$2")"
  printf '%b' "$3" > "$1/$2"
}

echo "== 正常系 =="
expect "一致していれば通る" 0 "$SCRIPT" "$(base ok)"
d="$(base order)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "y/**, x/**"\n---\n`.claude/rules/a.md` を読むこと。\n'
expect "applyTo の順序と、カンマの後の空白は問わない" 0 "$SCRIPT" "$d"
d="$(base unquoted)"; put "$d" .claude/rules/a.md '---\npaths:\n  - x/**\n  - '"'y/**'"'\n---\n# A\n'
expect "paths の項目は引用符が付かなくても、一重引用符でもよい" 0 "$SCRIPT" "$d"
d="$(base crlf)"
for f in .claude/rules/a.md .github/instructions/a.instructions.md .github/copilot-instructions.md; do sed -i 's/$/\r/' "$d/$f"; done
expect "CRLF の文書でも読める" 0 "$SCRIPT" "$d"
d="$(base onlya)"; rm -f "$d/.claude/rules/b.md" "$d/.github/copilot-instructions.md"
expect "常時の規則が無ければ copilot-instructions.md が無くても通る" 0 "$SCRIPT" "$d"
d="$(base onlyb)"; rm -f "$d/.claude/rules/a.md" "$d/.github/instructions/a.instructions.md"
expect "paths を持つ規則が無ければ instructions/ が空でも通る" 0 "$SCRIPT" "$d"
d="$(base otherkey)"; put "$d" .claude/rules/a.md '---\npaths:\n  - "x/**"\n  - "y/**"\ndescription: 説明\n---\n# A\n'
expect "paths の後に別のキーがあってもよい" 0 "$SCRIPT" "$d"

d="$(base glob)"; mkdir -p "$d/x" "$d/y"; : > "$d/x/f.txt"; : > "$d/y/g.txt"
expect "作業ディレクトリに glob に合うファイルがあっても、glob を展開せずに読む" 0 bash -c "cd '$d' && '$SCRIPT' '$d'"

echo "== 異常系: 規則ファイルと入口の対応 =="
d="$(base noentry)"; rm -f "$d/.github/instructions/a.instructions.md"
expect "paths を持つ規則に入口が無ければ落ちる" 1 "$SCRIPT" "$d"
d="$(base orphan)"; put "$d" .github/instructions/z.instructions.md '---\napplyTo: "z/**"\n---\n`.claude/rules/z.md` を読むこと。\n'
expect "規則ファイルの無い入口は落ちる" 1 "$SCRIPT" "$d"
d="$(base alwaysentry)"; put "$d" .github/instructions/b.instructions.md '---\napplyTo: "**"\n---\n`.claude/rules/b.md` を読むこと。\n'
expect "常時の規則（paths なし）に入口を重ねると落ちる" 1 "$SCRIPT" "$d"

echo "== 異常系: paths と applyTo =="
d="$(base missing)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "x/**"\n---\n`.claude/rules/a.md` を読むこと。\n'
expect "applyTo に glob が足りなければ落ちる" 1 "$SCRIPT" "$d"
d="$(base extra)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "x/**,y/**,z/**"\n---\n`.claude/rules/a.md` を読むこと。\n'
expect "applyTo に glob が余分にあれば落ちる" 1 "$SCRIPT" "$d"
d="$(base differ)"; put "$d" .claude/rules/a.md '---\npaths:\n  - "x/**"\n  - "w/**"\n---\n# A\n'
expect "paths を変えて applyTo が追従していなければ落ちる" 1 "$SCRIPT" "$d"

echo "== 異常系: 入口の本文 =="
d="$(base noref)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "x/**,y/**"\n---\n先に規則を読むこと。\n'
expect "本文が規則ファイルを指していなければ落ちる" 1 "$SCRIPT" "$d"
d="$(base wrongref)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "x/**,y/**"\n---\n`.claude/rules/b.md` を読むこと。\n'
expect "本文が別の規則ファイルを指していれば落ちる" 1 "$SCRIPT" "$d"
d="$(base refinfm)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "x/**,y/**"\ndescription: .claude/rules/a.md\n---\n先に規則を読むこと。\n'
expect "front matter の中の言及は本文の参照に数えない" 1 "$SCRIPT" "$d"

echo "== 異常系: 常時の規則の取り込み =="
d="$(base noimport)"; put "$d" .github/copilot-instructions.md '# 補足\n'
expect "常時の規則を copilot-instructions.md が取り込んでいなければ落ちる" 1 "$SCRIPT" "$d"
d="$(base noci)"; rm -f "$d/.github/copilot-instructions.md"
expect "copilot-instructions.md が無ければ落ちる（常時の規則がある）" 1 "$SCRIPT" "$d"
d="$(base wrongbase)"; put "$d" .github/copilot-instructions.md '@.claude/rules/b.md\n'
expect "@ の相対パスがファイルからの相対でなければ落ちる" 1 "$SCRIPT" "$d"
d="$(base prose)"; put "$d" .github/copilot-instructions.md '補足: @../.claude/rules/b.md を読むこと。\n'
expect "文中に書いただけでは取り込みに数えない" 1 "$SCRIPT" "$d"
d="$(base otherimport)"; put "$d" .github/copilot-instructions.md '@../.claude/rules/a.md\n'
expect "別の規則を取り込んでいても、常時の規則の取り込みの代わりにならない" 1 "$SCRIPT" "$d"
d="$(base nofm)"; put "$d" .claude/rules/a.md '---\nnote: paths を持たない\n---\n# A\n'
expect "front matter があっても paths が無ければ常時の規則として扱う（取り込みが無ければ落ちる）" 1 "$SCRIPT" "$d"

echo "== 異常系: 読めない形は通さない =="
d="$(base inline)"; put "$d" .claude/rules/a.md '---\npaths: ["x/**", "y/**"]\n---\n# A\n'
expect "paths のインライン配列は落ちる" 1 "$SCRIPT" "$d"
d="$(base noitems)"; put "$d" .claude/rules/a.md '---\npaths:\n---\n# A\n'
expect "paths の下に項目が無ければ落ちる" 1 "$SCRIPT" "$d"
d="$(base noapply)"; put "$d" .github/instructions/a.instructions.md '---\ndescription: 説明\n---\n`.claude/rules/a.md` を読むこと。\n'
expect "applyTo が無ければ落ちる" 1 "$SCRIPT" "$d"
d="$(base nofmi)"; put "$d" .github/instructions/a.instructions.md '`.claude/rules/a.md` を読むこと。\n'
expect "入口に front matter が無ければ落ちる" 1 "$SCRIPT" "$d"
d="$(base unclosed)"; put "$d" .claude/rules/a.md '---\npaths:\n  - "x/**"\n  - "y/**"\n# A\n'
expect "front matter が閉じていなければ落ちる" 1 "$SCRIPT" "$d"
d="$(base emptyglob)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "x/**,,y/**"\n---\n`.claude/rules/a.md` を読むこと。\n'
expect "applyTo に空の glob があれば落ちる" 1 "$SCRIPT" "$d"

d="$(base trailing)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: "x/**,y/**,"\n---\n`.claude/rules/a.md` を読むこと。\n'
expect "applyTo の末尾にカンマがあれば落ちる" 1 "$SCRIPT" "$d"
d="$(base leading)"; put "$d" .github/instructions/a.instructions.md '---\napplyTo: ",x/**,y/**"\n---\n`.claude/rules/a.md` を読むこと。\n'
expect "applyTo の先頭にカンマがあれば落ちる" 1 "$SCRIPT" "$d"

echo "== 出力 =="
d="$(base secret)"; put "$d" .claude/rules/a.md '---\npaths:\n  - "x/**"\n---\n# 秘密の本文\n'
expect "食い違いの出力に規則の本文を含まない" 0 not_contains "秘密の本文" "$SCRIPT" "$d"
d="$(base named)"; rm -f "$d/.github/instructions/a.instructions.md"
expect "食い違いはファイル名を出す" 0 contains "NG: .claude/rules/a.md" "$SCRIPT" "$d"

echo "== 使い方の誤り =="
expect "ROOT に .claude/rules/ が無ければ終了コード 2" 2 "$SCRIPT" "$TMP/does-not-exist"

echo
echo "結果: PASS=$PASS FAIL=$FAIL"
[[ "$FAIL" -eq 0 ]]
