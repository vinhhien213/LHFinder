#!/usr/bin/env bash
# Blocks commits that contain secrets. Never prints a matched value, only file:line and the rule.
# Usage: scripts/check-secrets.sh [--staged|--all]   (default: --staged)
# Suppress a known false positive by adding the text "lh-allow-secret" on that line.
set -euo pipefail

mode="${1:---staged}"
case "$mode" in
  --staged) list() { git diff --cached --name-only --diff-filter=ACMR; }
            read_file() { git show ":$1"; } ;;
  --all)    list() { git ls-files; }
            read_file() { cat -- "$1"; } ;;
  *) echo "usage: $0 [--staged|--all]" >&2; exit 2 ;;
esac

fail=0

# 1) Files that must never be committed.
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$f" in
    .env.example) ;;
    .env|.env.*|*/.env|*/.env.*|.dev.vars|*/.dev.vars|*.pem|*.key|*.p12|*.p8|*.cer|*.keystore|\
    *.mobileprovision|*.provisionprofile|Local.xcconfig|*.local.xcconfig|*.dmg|*.ipa)
      echo "BLOCKED file (secret or signing material): $f"; fail=1 ;;
  esac
done < <(list)

# 2) Secret-looking content.
rules=(
  "private key|-----BEGIN [A-Z ]*PRIVATE KEY-----"
  "AWS access key|AKIA[0-9A-Z]{16}"
  "GitHub token|gh[pousr]_[A-Za-z0-9]{30,}"
  "GitHub fine-grained token|github_pat_[A-Za-z0-9_]{20,}"
  "Slack token|xox[baprs]-[A-Za-z0-9-]{10,}"
  "Google API key|AIza[0-9A-Za-z_-]{35}"
  "OpenAI-style key|sk-[A-Za-z0-9]{32,}"
  "hard-coded credential|(api[_-]?key|secret|token|passw(or)?d|bearer)[A-Za-z0-9_]*[[:space:]]*[:=][[:space:]]*[\"'][A-Za-z0-9/+_=.-]{16,}[\"']"
)
while IFS= read -r f; do
  [ -z "$f" ] && continue
  [ "$f" = "scripts/check-secrets.sh" ] && continue
  content="$(read_file "$f" 2>/dev/null || true)"
  [ -z "$content" ] && continue
  printf '%s' "$content" | grep -Iq . || continue            # skip binary
  for r in "${rules[@]}"; do
    name="${r%%|*}"; pattern="${r#*|}"
    # -e keeps patterns that start with "-" from being read as options.
    # grep exit 0 = match, 1 = no match, anything else = error (treated as a failure, never skipped).
    set +e
    matches="$(printf '%s\n' "$content" | grep -inE -e "$pattern")"; rc=$?
    set -e
    if [ "$rc" -gt 1 ]; then
      echo "ERROR: rule '$name' could not run on $f (grep exit $rc)" >&2; fail=1; continue
    fi
    lines="$(printf '%s\n' "$matches" | grep -v 'lh-allow-secret' | cut -d: -f1 | grep -E '^[0-9]+$' | tr '\n' ',' || true)"
    if [ -n "$lines" ]; then
      echo "BLOCKED content ($name): $f line(s) ${lines%,}"; fail=1
    fi
  done
done < <(list)

if [ "$fail" -ne 0 ]; then
  echo "Secret check FAILED. Remove the secret, rotate it if it was ever pushed, then retry." >&2
  exit 1
fi
echo "Secret check passed ($mode)."
