#!/bin/bash
#
# Checks that AI-agent documentation stays lean and internally consistent:
#   1. AGENTS.md size gate (Codex project_doc_max_bytes is 32 KiB — anything
#      larger gets silently truncated for Codex users).
#   2. Relative links in AGENTS.md and ARCHITECTURE.md resolve to existing files.
#   3. Skill frontmatter conforms to the Agent Skills spec (name <= 64 chars,
#      description <= 1024 chars, name matches directory).
#
# Exits non-zero on any failure. Run from the repository root.

set -o errexit
set -o nounset
set -o pipefail

HARD_LIMIT=32768   # bytes; Codex chain budget
SOFT_LIMIT=16384   # bytes; warning only
FAILED=0

check_size() {
  local file="$1"
  local size
  size=$(wc -c < "${file}")
  if [ "${size}" -ge "${HARD_LIMIT}" ]; then
    echo "FAIL: ${file} is ${size} bytes (>= ${HARD_LIMIT} hard limit)"
    FAILED=1
  elif [ "${size}" -ge "${SOFT_LIMIT}" ]; then
    echo "WARN: ${file} is ${size} bytes (>= ${SOFT_LIMIT} soft limit)"
  else
    echo "OK: ${file} is ${size} bytes"
  fi
}

check_links() {
  local file="$1"
  local broken=0
  # Extract relative markdown link targets, resolve against the file's directory
  while IFS= read -r target; do
    local dir
    dir=$(dirname "${file}")
    if [ ! -e "${dir}/${target}" ]; then
      echo "FAIL: broken link in ${file}: ${target}"
      broken=1
      FAILED=1
    fi
  done < <(grep -oE '\]\((\./|\.\./|[a-zA-Z0-9_-])([a-zA-Z0-9_./-]*)\)' "${file}" \
    | sed -E 's/^\]\(//; s/\)$//' \
    | grep -v '^http' | grep -v '^#' || true)
  if [ "${broken}" -eq 0 ]; then
    echo "OK: all relative links in ${file} resolve"
  fi
}

check_skills() {
  local skills_dir="$1"
  for skill_md in "${skills_dir}"/*/SKILL.md; do
    [ -e "${skill_md}" ] || continue
    local dir_name skill_name
    dir_name=$(basename "$(dirname "${skill_md}")")
    skill_name=$(awk -F': ' '/^name:/{print $2; exit}' "${skill_md}")
    if [ -z "${skill_name}" ]; then
      echo "FAIL: ${skill_md} missing frontmatter name"
      FAILED=1
      continue
    fi
    if [ "${#skill_name}" -gt 64 ]; then
      echo "FAIL: ${skill_md} name exceeds 64 chars (${#skill_name})"
      FAILED=1
    fi
    if [ "${skill_name}" != "${dir_name}" ]; then
      echo "FAIL: ${skill_md} name '${skill_name}' != directory '${dir_name}'"
      FAILED=1
    fi
    local desc_len
    desc_len=$(awk '/^description:/{sub(/^description: /,""); print length($0); exit}' "${skill_md}")
    if [ -z "${desc_len}" ] || [ "${desc_len}" -gt 1024 ]; then
      echo "FAIL: ${skill_md} description missing or > 1024 chars (len=${desc_len:-0})"
      FAILED=1
    fi
  done
  echo "OK: skill frontmatter checks done for ${skills_dir}"
}

check_size "AGENTS.md"
check_links "AGENTS.md"
if [ -e "ARCHITECTURE.md" ]; then
  check_links "ARCHITECTURE.md"
fi
if [ -d ".claude/skills" ]; then
  check_skills ".claude/skills"
fi

if [ "${FAILED}" -ne 0 ]; then
  echo "agent-docs checks FAILED"
  exit 1
fi
echo "agent-docs checks passed"
