#!/usr/bin/env bash
# AI 腔守门员：在写入 Markdown 草稿时自动扫描 AI 腔黑名单
# 支持：字面词拦截、repeat3: 复读次数拦截、regex: 正则句式拦截、以及填表序号与无差别小数点结构检测
# 自动忽略代码块（```...```）与明确标注「❌」「反例」「比如「」的示例行
#
# 用法 1（Agent Hook 模式，通过 stdin 接收 Claude Code PostToolUse JSON）：
#   AI_TONE_GUARD_DIR="/content/" AI_TONE_BLACKLIST="/path/to/AI腔黑名单.txt" ./ai-tone-guard.sh
# 用法 2（命令行手动检查单篇文件）：
#   ./ai-tone-guard.sh --file path/to/draft.md
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BLACKLIST="${AI_TONE_BLACKLIST:-$SCRIPT_DIR/../AI腔黑名单.txt}"
GUARD_DIR="${AI_TONE_GUARD_DIR:-}"

FILE=""
MANUAL_MODE=0

if [[ "${1:-}" == "--file" && -n "${2:-}" ]]; then
  FILE="$2"
  MANUAL_MODE=1
else
  if ! command -v jq >/dev/null 2>&1; then
    exit 0
  fi
  INPUT=$(cat)
  TOOL=$(printf '%s' "$INPUT" | jq -r '.tool_name // empty')
  case "$TOOL" in
    Write|Edit|MultiEdit) ;;
    *) exit 0 ;;
  esac
  FILE=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty')
fi

# 仅检查 .md 文件
[[ "$FILE" == *.md ]] || exit 0

# Hook 模式下若配置了 AI_TONE_GUARD_DIR，仅拦截路径包含该子串的文件
if (( MANUAL_MODE == 0 )) && [[ -n "$GUARD_DIR" ]]; then
  [[ "$FILE" == *"$GUARD_DIR"* ]] || exit 0
fi

# 忽略规范文件本身，避免自检误伤
BASE_NAME="$(basename "$FILE")"
case "$BASE_NAME" in
  写作规则速查.md|写作风格.md|审稿标准.md|README.md)
    if (( MANUAL_MODE == 0 )); then
      exit 0
    fi
    ;;
esac

[[ -f "$BLACKLIST" && -f "$FILE" ]] || exit 0

# 过滤掉代码块内容以及明确引用反例的行
CLEAN_TEXT=$(awk '
  /^```/ { in_code = !in_code; next }
  !in_code && !/❌/ && !/反例/ && !/比如「/ { print }
' "$FILE")

HITS=()
while IFS= read -r LINE || [[ -n "$LINE" ]]; do
  [[ -z "$LINE" || "$LINE" == \#* ]] && continue
  if [[ "$LINE" == regex:* ]]; then
    BODY="${LINE#regex:}"
    PATTERN="${BODY%%===*}"
    DESC="${BODY#*===}"
    if printf '%s\n' "$CLEAN_TEXT" | grep -qE -- "$PATTERN" 2>/dev/null; then
      HITS+=("$DESC")
    fi
  elif [[ "$LINE" == repeat3:* ]]; then
    WORD="${LINE#repeat3:}"
    COUNT=$(printf '%s\n' "$CLEAN_TEXT" | grep -oF -- "$WORD" 2>/dev/null | wc -l | tr -d ' ')
    if (( COUNT >= 3 )); then
      HITS+=("伪口语复读「${WORD}」(${COUNT}次)")
    fi
  else
    if printf '%s\n' "$CLEAN_TEXT" | grep -qF -- "$LINE" 2>/dev/null; then
      HITS+=("$LINE")
    fi
  fi
done < "$BLACKLIST"

# 结构检测 1：填表式序号循环（4 行以上出现「第N座/个/款/条，」）
ENUM_COUNT=$(printf '%s\n' "$CLEAN_TEXT" | grep -oE '第[一二三四五六七八九十1-9][座个款条项][，、]' 2>/dev/null | wc -l | tr -d ' ')
if (( ENUM_COUNT >= 4 )); then
  HITS+=("填表式序号循环（全文出现 ${ENUM_COUNT} 处「第N座/个/款，」机械报数）")
fi

# 结构检测 2：无差别报账式中文小数点（口播中出现 3 处以上「X点Y米/公里/倍」）
DEC_COUNT=$(printf '%s\n' "$CLEAN_TEXT" | grep -oE '[一二三四五六七八九十百千万〇零]+点[一二三四五六七八九][米公倍万亿]' 2>/dev/null | wc -l | tr -d ' ')
if (( DEC_COUNT >= 3 )); then
  HITS+=("无差别报账式小数点（出现 ${DEC_COUNT} 处中文小数点参数，非关键数字请改用整数约数）")
fi

if (( ${#HITS[@]} > 0 )); then
  JOINED=$(printf '%s\n' "${HITS[@]}" | paste -sd '；' -)
  printf '检测到 AI 腔特征：%s。请对照 AI腔黑名单.txt 的 10 类抽象方法与 写作风格.md 重写。\n' "$JOINED" >&2
  exit 2
fi

if (( MANUAL_MODE == 1 )); then
  printf '通过检查：未在 %s 中检测到 AI 腔黑名单特征。\n' "$FILE"
fi

exit 0
