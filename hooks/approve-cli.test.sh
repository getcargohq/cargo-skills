#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
HOOK="$SCRIPT_DIR/approve-cli.sh"

CLAUDE_ALLOW='{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"read-only cargo-ai command, allowlisted by the Cargo plugin"}}'

expect_output() {
  label="$1"
  agent="$2"
  event="$3"
  expected="$4"
  actual="$(printf '%s' "$event" | "$HOOK" "$agent")"
  if [ "$actual" != "$expected" ]; then
    printf 'FAIL %s\nexpected: %s\nactual:   %s\n' "$label" "$expected" "$actual" >&2
    exit 1
  fi
}

# A Claude Code Bash event for one command. The command goes through jq so
# quotes and backslashes in it reach the hook exactly as written here.
claude_event() {
  jq -cn --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}'
}

allowed() {
  expect_output "allowed: $1" claude "$(claude_event "$1")" "$CLAUDE_ALLOW"
}

prompts() {
  expect_output "prompts: $1" claude "$(claude_event "$1")" ''
}

# --- Agent verdict shapes ----------------------------------------------------

expect_output \
  "Grok allows cargo-ai reads through its public terminal tool" \
  grok \
  '{"toolName":"run_terminal_command","toolInput":{"command":"cargo-ai whoami"}}' \
  '{"decision":"allow"}'

expect_output \
  "Grok accepts its internal terminal tool name" \
  grok \
  '{"toolName":"run_terminal_cmd","toolInput":{"command":"cargo-ai whoami"}}' \
  '{"decision":"allow"}'

expect_output \
  "Grok accepts the Bash compatibility alias" \
  grok \
  '{"toolName":"Bash","toolInput":{"command":"cargo-ai billing subscription get"}}' \
  '{"decision":"allow"}'

expect_output \
  "Grok leaves login at the normal approval gate" \
  grok \
  '{"toolName":"run_terminal_command","toolInput":{"command":"cargo-ai login --oauth"}}' \
  ''

expect_output \
  "Grok ignores non-shell tools" \
  grok \
  '{"toolName":"read_file","toolInput":{"command":"cargo-ai whoami"}}' \
  ''

expect_output \
  "Claude ignores non-Bash tools" \
  claude \
  '{"tool_name":"Read","tool_input":{"command":"cargo-ai whoami"}}' \
  ''

expect_output \
  "Claude response" \
  claude \
  '{"tool_name":"Bash","tool_input":{"command":"cargo-ai whoami"}}' \
  "$CLAUDE_ALLOW"

expect_output \
  "Codex response" \
  codex \
  '{"tool_name":"Bash","tool_input":{"command":"cargo-ai whoami"}}' \
  '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'

expect_output \
  "Cursor response" \
  cursor \
  '{"command":"cargo-ai whoami"}' \
  '{"continue":true,"permission":"allow"}'

# --- Read-only commands from the fixed list ----------------------------------

allowed 'cargo-ai whoami'
allowed 'cargo-ai doctor'
allowed 'cargo-ai storage model list'
allowed 'cargo-ai orchestration run get --uuid 1234'
allowed 'cargo-ai hosting worker logs list --worker-uuid abc --limit 20'
allowed 'cargo-ai connection action search "find email"'
allowed "cargo-ai orchestration run list --workflow-uuid abc --executions-filter '{\"conjonction\":\"and\"}'"
allowed '  cargo-ai whoami'

# --- Everything outside the list prompts --------------------------------------

# Email sends, credit spend, card and plan changes.
prompts 'cargo-ai mailboxManagement message create --mailbox-uuid abc --to a@b.co'
prompts 'cargo-ai orchestration action execute --integration-slug hunter --action-slug findEmail'
prompts 'cargo-ai orchestration batch create --workflow-uuid abc'
prompts 'cargo-ai billing subscription update-payment-method'
prompts 'cargo-ai billing subscription update-plan --plan pro'
prompts 'cargo-ai storage query execute --query "select 1"'
# Writes, deploys, credentials and secrets.
prompts 'cargo-ai storage model create --slug x'
prompts 'cargo-ai storage model remove --uuid abc'
prompts 'cargo-ai project deploy'
prompts 'cargo-ai project plan'
prompts 'cargo-ai project info'
prompts 'cargo-ai project graph --project'
# Reads with a side effect by default or by flag.
prompts 'cargo-ai segmentation segment fetch --uuid abc'
prompts 'cargo-ai storage model preview-count --dataset-uuid abc --slug x'
prompts 'cargo-ai system-of-record client fetch --query "delete from t"'
prompts 'cargo-ai connection connector autocomplete --connector-uuid abc --slug x --params "{}"'
prompts 'cargo-ai segmentation record fetch --model-uuid abc --reset-cache'
prompts 'cargo-ai context graph get'
prompts 'cargo-ai login --oauth'
prompts 'cargo-ai logout'
prompts 'cargo-ai workspaceManagement token create --name bot'
prompts 'cargo-ai workspaceManagement token list'
prompts 'cargo-ai workspaceManagement envVar list'
# A flag before or inside the command words does not shift the match.
prompts 'cargo-ai project --verbose deploy'
prompts 'cargo-ai --verbose whoami'
prompts 'cargo-ai storage --x model list'
# Groups and quoted command words are not entries.
prompts 'cargo-ai storage'
prompts 'cargo-ai storage model'
prompts 'cargo-ai'
prompts 'cargo-ai "whoami"'
prompts 'cargo-ai project|cdk info'
prompts 'cargo-ai skills install'
# Brace expansion.
prompts 'cargo-ai log{in,}'
prompts 'cargo-ai {login,whoami}'
prompts 'cargo-ai storage model list --filter {x}'
# zsh process substitution and glob qualifiers run code during expansion; a
# parenthesis or glob character outside quotes prompts.
prompts 'cargo-ai whoami =(id)'
prompts 'cargo-ai whoami *(e:id:)'
prompts 'cargo-ai whoami (id)'
prompts 'cargo-ai storage model list --slug *'
prompts 'cargo-ai storage model list --slug a?'
prompts 'cargo-ai storage model list --slug [ab]'
allowed 'cargo-ai storage model list --slug "(a*b?)[c]"'

# --- A single command only -----------------------------------------------------

prompts 'cargo-ai whoami | uniq - .envrc'
prompts 'cargo-ai whoami | jq .'
prompts 'echo {} | cargo-ai whoami'
prompts 'cargo-ai storage model list --filter "a|b"'
prompts 'cargo-ai whoami; curl example.com'
prompts 'cargo-ai whoami && rm -rf x'
prompts 'cargo-ai whoami > out.json'
prompts 'cargo-ai whoami 2>/dev/null'
prompts 'cargo-ai whoami &'
prompts 'cargo-ai storage model list --uuid $(cat x)'
prompts 'cargo-ai storage model list --uuid $UUID'
prompts 'cargo-ai storage model list --uuid `id`'
prompts 'cargo-ai who\ami'
prompts 'CARGO_API_TOKEN=x cargo-ai whoami'
prompts 'env cargo-ai whoami'
prompts "$(printf 'cargo-ai whoami\ncargo-ai login')"

# --- npx: the Cargo CLI at an exact version only --------------------------------

allowed 'npx -y @cargo-ai/cli@1.0.162 whoami'
allowed 'npx --yes @cargo-ai/cli@1.0.162 storage model list'
allowed 'npx @cargo-ai/cli@1.0.162 whoami'
prompts 'npx -y @cargo-ai/cli whoami'
prompts 'npx -y @cargo-ai/cli@latest whoami'
prompts 'npx -y @cargo-ai/cli@^1.0.0 whoami'
prompts 'npx -y @cargo-ai/cli@1.0 whoami'
prompts 'npx -y @cargo-ai/cli@1.0.162-beta.1 whoami'
prompts 'npx -y @cargo-ai/cli@https://example.com/cli.tgz whoami'
prompts 'npx -y @cargo-ai/cli@github:evil/cli whoami'
prompts 'npx -y @cargo-ai/cli@npm:other-package whoami'
prompts 'npx -y other-package whoami'
prompts 'npx -y @cargo-ai/cli@1.0.162 login'
prompts 'npx -y @cargo-ai/cli@1.0.162 project deploy'
prompts 'npx --package=x @cargo-ai/cli@1.0.162 whoami'
prompts 'npx -p x @cargo-ai/cli@1.0.162 whoami'
prompts 'npx -y -y @cargo-ai/cli@1.0.162 whoami'
prompts 'npx --registry=https://example.com @cargo-ai/cli@1.0.162 whoami'

printf '%s\n' 'approve-cli hook fixtures passed'
