# shellcheck shell=bash
# Rule helpers for yamlcheck. Sourced by bin/yamlcheck, never run directly.

YC_TAB=$'\t'
YC_RULE_TABS=1
YC_RULE_TRAILING=1
YC_RULE_INDENT=2
YC_RULE_DUP_KEYS=1
YC_RULE_FINAL_NEWLINE=1

yc_emit() {
  printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4"
}

yc_json_escape() {
  printf '%s' "$1" | sed -e 's/[\"]/\\&/g'
}

yc_read_config() {
  local file="$1" line key value
  [ -f "$file" ] || return 0
  if ! command -v python3 >/dev/null 2>&1; then
    printf 'yamlcheck: python3 missing, keeping built-in rules\n' >&2
    return 0
  fi
  while IFS= read -r line; do
    key=${line%%=*}
    value=${line#*=}
    case "$key" in
      YC_RULE_TABS|YC_RULE_TRAILING|YC_RULE_INDENT|YC_RULE_DUP_KEYS|YC_RULE_FINAL_NEWLINE) ;;
      *) continue ;;
    esac
    case "$value" in
      ''|*[!0-9]*) continue ;;
    esac
    printf -v "$key" '%s' "$value"
  done < <(python3 - "$file" <<'PY'
import json
import sys

names = {
    "tabs": "YC_RULE_TABS",
    "trailing_whitespace": "YC_RULE_TRAILING",
    "indent_multiple": "YC_RULE_INDENT",
    "duplicate_keys": "YC_RULE_DUP_KEYS",
    "final_newline": "YC_RULE_FINAL_NEWLINE",
}
try:
    with open(sys.argv[1], encoding="utf-8") as handle:
        rules = json.load(handle).get("rules", {})
except (OSError, ValueError):
    sys.exit(0)
for name, var in names.items():
    value = rules.get(name)
    if isinstance(value, bool):
        value = int(value)
    if isinstance(value, int) and value >= 0:
        print(f"{var}={value}")
PY
)
}

yc_check_tabs() {
  local file="$1" line number=0
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1))
    case "$line" in
      *"$YC_TAB"*) yc_emit "$file" "$number" tabs "indentation uses a tab character" ;;
    esac
  done < "$file"
}

yc_check_trailing() {
  local file="$1" line number=0
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1))
    case "$line" in
      *[![:space:]]*[[:space:]]) yc_emit "$file" "$number" trailing_whitespace "line ends with whitespace" ;;
    esac
  done < "$file"
}

yc_check_indent() {
  local file="$1" line number=0 stripped spaces
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1))
    stripped=${line#"${line%%[! ]*}"}
    spaces=$(( ${#line} - ${#stripped} ))
    if [ "$spaces" -gt 0 ] && [ $((spaces % YC_RULE_INDENT)) -ne 0 ]; then
      yc_emit "$file" "$number" indent "indent of $spaces spaces is not a multiple of $YC_RULE_INDENT"
    fi
  done < "$file"
}

yc_check_duplicate_keys() {
  local file="$1" line number=0 stripped indent key slot
  local -A seen=()
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1))
    stripped=${line#"${line%%[! ]*}"}
    indent=$(( ${#line} - ${#stripped} ))
    case "$stripped" in
      ''|'#'*|'-'*) continue ;;
    esac
    key=${stripped%%:*}
    if [ "$key" = "$stripped" ]; then
      continue
    fi
    key=${key%"${key##*[! ]}"}
    case "$key" in
      ''|*[!A-Za-z0-9_.-]*) continue ;;
    esac
    slot="$indent:$key"
    if [ -n "${seen[$slot]:-}" ]; then
      yc_emit "$file" "$number" duplicate_key "key '$key' repeats at indent $indent"
    else
      seen[$slot]=$number
    fi
  done < "$file"
}

yc_check_final_newline() {
  local file="$1" lines
  [ -s "$file" ] || return 0
  if [ -n "$(tail -c 1 "$file")" ]; then
    lines=$(wc -l < "$file" | tr -d ' ')
    yc_emit "$file" "$((lines + 1))" final_newline "file does not end with a newline"
  fi
}

yc_run_rules() {
  local file="$1"
  if [ "$YC_RULE_TABS" = "1" ]; then yc_check_tabs "$file"; fi
  if [ "$YC_RULE_TRAILING" = "1" ]; then yc_check_trailing "$file"; fi
  if [ "$YC_RULE_INDENT" -gt 1 ]; then yc_check_indent "$file"; fi
  if [ "$YC_RULE_DUP_KEYS" = "1" ]; then yc_check_duplicate_keys "$file"; fi
  if [ "$YC_RULE_FINAL_NEWLINE" = "1" ]; then yc_check_final_newline "$file"; fi
}
