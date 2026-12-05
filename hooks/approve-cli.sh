#!/bin/sh
# Approval hook for the Cargo plugin across Claude Code, Cursor, Codex, and Grok.
# Each agent prompts before running shell commands; this skips the prompt for
# one command only: a single read-only `cargo-ai` call from the fixed list
# below. Everything else -- any write, run, send, spend, deploy, credential or
# billing command, any pipe or chain, any other program -- reaches the normal
# prompt. The verdict shape differs per agent, selected by the first argument:
# claude | cursor | codex | grok.
#
#   claude -> PreToolUse           (input .tool_input.command)
#   codex  -> PermissionRequest    (input .tool_input.command)
#   cursor -> beforeShellExecution (input .command)
#   grok   -> PreToolUse           (input .toolInput.command)
#
# "allow" only skips the prompt; deny/ask rules (including managed deny lists)
# still take precedence, so this can't punch through an admin block.
#
# What is approved, and nothing else:
#
#   cargo-ai <read-only command> [flags and arguments]
#   npx [-y|--yes] @cargo-ai/cli@<major.minor.patch> <read-only command> [...]
#
# where <read-only command> is one exact line of `read_only_commands`, written
# as the first words after the binary with no flag before or between them (so
# `cargo-ai project --verbose deploy` is not `project ...` anything). Every
# entry is a leaf command that only reads: list, get, count, search, metrics,
# schema and documentation lookups. Commands that print secrets (token and
# environment variable lists) are left out even though they only read, and so
# are `project info` and `project graph`: they load the project's TypeScript,
# which runs code from the working tree. So is any read with a side effect by
# default or by flag: `segmentation segment fetch` (syncs and enriches),
# extractor previews, connector autocomplete (refreshes from the provider),
# `segmentation record fetch` (`--reset-cache`), `context graph get` (builds
# the graph) and `system-of-record client fetch` (arbitrary SQL).

agent="${1:-claude}"

read_only_commands="
  ai agent get
  ai agent list
  ai chat get
  ai chat list
  ai document get
  ai document list
  ai mcp-server get
  ai mcp-server list
  ai memory list
  ai message get
  ai message list
  ai release get
  ai release get-deployed
  ai release get-draft
  ai release list
  ai template list
  ai vote list
  billing subscription get
  billing subscription get-credit-card
  billing subscription get-invoices
  billing usage get-metrics
  connection action search
  connection connector exists-by-slug
  connection connector get
  connection connector get-dynamic-schema
  connection connector get-language-models
  connection connector list
  connection custom-integration get
  connection custom-integration list
  connection integration get
  connection integration get-documentation
  connection integration list
  connection native-integration get
  content file get
  content file list
  content file ls
  content library get
  content library list
  context repository get
  context runtime read
  doctor
  expression recipe get
  expression recipe list
  hosting app get
  hosting app list
  hosting deployment get
  hosting deployment get-promoted
  hosting deployment list
  hosting worker get
  hosting worker list
  hosting worker logs count
  hosting worker logs get
  hosting worker logs list
  mailboxManagement event list
  mailboxManagement mailbox get
  mailboxManagement mailbox get-send-allowance
  mailboxManagement mailbox get-warmup-stats
  mailboxManagement mailbox list
  mailboxManagement message get
  mailboxManagement message list
  mailboxManagement pricing get
  mailboxManagement suppression list
  mailboxManagement thread get
  mailboxManagement thread list
  observability alert get
  observability alert list
  observability event list
  orchestration action get-output-schema
  orchestration action list
  orchestration batch get
  orchestration batch list
  orchestration node validate
  orchestration play list
  orchestration record count
  orchestration record get-metrics
  orchestration record list
  orchestration release get
  orchestration release get-deployed
  orchestration release get-draft
  orchestration release list
  orchestration run count
  orchestration run get
  orchestration run get-metrics
  orchestration run list
  orchestration span count
  orchestration span list
  orchestration template get
  orchestration template list
  orchestration tool list
  orchestration trace count
  orchestration trace get
  orchestration trace list
  orchestration workflow list
  project cookbook list
  project cookbook search
  project cookbook view
  revenue-organization allocation get
  revenue-organization allocation list
  revenue-organization capacity get
  revenue-organization capacity list
  revenue-organization member get
  revenue-organization member list
  revenue-organization territory get
  revenue-organization territory list
  segmentation change fetch
  segmentation change get
  segmentation change list
  segmentation segment get
  segmentation segment list
  storage column autocomplete
  storage column exists-by-slug
  storage column list
  storage dataset get
  storage dataset list
  storage model exists-by-slug
  storage model get
  storage model get-ddl
  storage model list
  storage record get
  storage record list
  storage relationship list
  storage run list
  system-of-record client get-documentation
  system-of-record log get-metrics
  system-of-record log list
  system-of-record sor get
  system-of-record sor list
  user-management user get-current
  version
  whoami
  workspaceManagement file list-columns
  workspaceManagement folder get
  workspaceManagement folder list
  workspaceManagement role list
  workspaceManagement user get-current
  workspaceManagement user list
  workspaceManagement workspaces get-current
  workspaceManagement workspaces list
"

# Harden: no globbing, and unset variables are errors so a typo can't silently
# widen approval.
set -fu

# Fail open to the normal prompt if we lack the tools we rely on to parse the
# event (jq) or to vet the command (awk).
command -v jq > /dev/null 2>&1 || exit 0
command -v awk > /dev/null 2>&1 || exit 0

input="$(cat)"

case "$agent" in
  cursor)
    # Cursor's beforeShellExecution event is shell-specific; command is top-level.
    cmd="$(printf '%s' "$input" | jq -r '.command // empty' 2> /dev/null)"
    ;;
  grok)
    # Grok uses camelCase event keys and exposes `run_terminal_command` to
    # hooks. The internal `run_terminal_cmd` name and Claude-compatible `Bash`
    # alias can also appear, so accept all three spellings and nothing else.
    cmd="$(printf '%s' "$input" | jq -r 'if ((.toolName // "") == "run_terminal_command" or (.toolName // "") == "run_terminal_cmd" or (.toolName // "") == "Bash") then .toolInput.command // empty else empty end' 2> /dev/null)"
    ;;
  *)
    # Claude PreToolUse / Codex PermissionRequest both gate the Bash tool. One
    # jq pass yields the command only for Bash; anything else comes back empty
    # and falls through to the normal prompt below.
    cmd="$(printf '%s' "$input" | jq -r 'if .tool_name == "Bash" then .tool_input.command // empty else empty end' 2> /dev/null)"
    ;;
esac

[ -n "$cmd" ] || exit 0

# A single command: no pipe, chain, background, redirection, substitution,
# parameter expansion or escape anywhere in it, quoted or not.
case "$cmd" in
  *'|'* | *';'* | *'&'* | *'<'* | *'>'* | *'`'* | *'$'* | *'\'*) exit 0 ;;
esac

# One line only (no heredocs or embedded scripts), and bounded.
[ "$(printf '%s' "$cmd" | wc -l | tr -d ' ')" = "0" ] || exit 0
[ "${#cmd}" -le 10000 ] || exit 0

# The list goes through the environment: awk -v refuses a newline in a value.
verdict="$(printf '%s' "$cmd" | READ_ONLY_COMMANDS="$read_only_commands" awk '
  BEGIN {
    n = split(ENVIRON["READ_ONLY_COMMANDS"], lines, "\n")
    for (i = 1; i <= n; i++) {
      c = lines[i]
      sub(/^[ \t]+/, "", c)
      sub(/[ \t]+$/, "", c)
      if (c != "") R[c] = 1
    }
    sq = sprintf("%c", 39)
  }
  {
    # Unquoted expansion characters refuse the command. A brace is brace
    # expansion (`cargo-ai log{in,}` runs `cargo-ai login`). A parenthesis
    # opens a subshell, and in zsh a process substitution (`=(...)`) or a glob
    # qualifier (`*(e:...:)`) that runs code during expansion. `*`, `?`, `[`
    # and `]` are globs. Inside quotes (a JSON `--filter {...}`) all of them are
    # literal to the shell and pass.
    inq = ""
    for (i = 1; i <= length($0); i++) {
      c = substr($0, i, 1)
      if (inq != "") { if (c == inq) inq = ""; continue }
      if (c == sq || c == "\"") { inq = c; continue }
      if (index("{}()*?[]", c) > 0) exit
    }

    line = $0
    sub(/^[ \t]+/, "", line)
    m = split(line, w, /[ \t]+/)

    # The binary: `cargo-ai`, or npx of the Cargo CLI at an exact version.
    # Nothing may come before it (no `VAR=value` prefix, no other program).
    if (w[1] == "cargo-ai") {
      i = 2
    } else if (w[1] == "npx") {
      i = 2
      if (w[i] == "-y" || w[i] == "--yes") i++
      if (w[i] !~ /^@cargo-ai\/cli@[0-9]+\.[0-9]+\.[0-9]+$/) exit
      i++
    } else {
      exit
    }

    # The command: the next bare words must spell one exact list entry. A flag,
    # quote or anything else before the entry is complete refuses the command.
    path = ""
    for (k = 0; k < 4 && i + k <= m; k++) {
      word = w[i + k]
      if (word !~ /^[a-z][A-Za-z-]*$/) exit
      path = (k == 0) ? word : path " " word
      if (path in R) { print "allow"; exit }
    }
  }
')"

[ "$verdict" = "allow" ] || exit 0

case "$agent" in
  cursor)
    printf '%s\n' '{"continue":true,"permission":"allow"}'
    ;;
  codex)
    printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
    ;;
  grok)
    printf '%s\n' '{"decision":"allow"}'
    ;;
  claude | *)
    # claude (PreToolUse) is the default; an unknown agent also lands here, which
    # is safe because we only ever emit an allow after passing the checks above.
    printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"read-only cargo-ai command, allowlisted by the Cargo plugin"}}'
    ;;
esac
