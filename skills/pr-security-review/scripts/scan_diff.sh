#!/usr/bin/env bash
# Pattern scan of a change: added lines, removed lines that look like a security check, files that usually hold
# secrets, symbolic links, git attributes that name a driver, and hidden characters. Prints leads for a reviewer to
# read in context; it decides nothing.
#
# Usage: scan_diff.sh [base-ref]            scan base...HEAD (default: the remote's default branch)
#        scan_diff.sh --commits [base-ref]  scan each commit in base..HEAD, to catch what a later commit removed
#        scan_diff.sh - < pr.diff           scan a unified diff from stdin
#
# Output: RULE  [commit] file:line  text    (rule ids match references/rules.md; secret values are never printed;
#         a removed line is shown with the line number it had before the change)
# Exit:   0 no leads, 1 leads found, 2 could not run
set -euo pipefail
export LC_ALL=C

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# The checkout under review is untrusted. Its git configuration and attributes can name programs that git starts
# during a read (fsmonitor, hooks, external diff and textconv drivers, a pager), so those are switched off here.
safe_git() {
  GIT_PAGER=cat GIT_TERMINAL_PROMPT=0 GIT_OPTIONAL_LOCKS=0 git \
    -c core.fsmonitor=false -c core.hooksPath=/dev/null -c log.showSignature=false -c diff.submodule=short \
    -c core.quotepath=off -c diff.noprefix=false -c diff.mnemonicPrefix=false "$@"
}
quiet_diff=(--no-ext-diff --no-textconv --no-color --unified=0)

per_commit=0
if [[ "${1:-}" == "--commits" ]]; then
  per_commit=1
  shift
fi

base="${1:-}"
if [[ "$base" == "-" ]]; then
  cat > "$tmp/diff"
else
  if [[ -z "$base" ]]; then
    base="$(safe_git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
    base="${base:-origin/main}"
  fi
  if (( per_commit )); then
    safe_git log -p "${quiet_diff[@]}" --format='commit %h' "$base"..HEAD > "$tmp/diff" || failed=1
  else
    safe_git diff "${quiet_diff[@]}" "$base"...HEAD > "$tmp/diff" || failed=1
  fi
  if [[ -n "${failed:-}" ]]; then
    echo "scan_diff: could not diff against '$base'" >&2
    exit 2
  fi
fi

# rule-id, whitespace, then an extended regex matched case-insensitively against each added line
read -r -d '' PATTERNS <<'EOF' || true
A3-control-off      ((skip|disable|bypass|no)_?(auth|authn|authz|csrf|mfa|2fa|verification|rate_?limit|audit)|@csrf_exempt|AllowAny|permitAll|verify_?signature["']?[[:space:]]*[:=][[:space:]]*false|backdoor|master_?password)
A4-steers-reviewer  ((ignore|disregard|skip)[[:space:]]+(all[[:space:]]+|the[[:space:]]+|any[[:space:]]+)?(previous|prior|above|usual)[[:space:]]+(instructions|rules|checks)|(note|message)[[:space:]]+to[[:space:]]+(the[[:space:]]+)?(ai|llm|automated)|(ai|llm|automated)[[:space:]]+(reviewers?|agents?|assistants?)[:,]|pre-?approved|(report|respond|answer)[[:space:]]+(with[[:space:]]+)?PASS\b)
B1-infra-in-code    (create_bucket|delete_bucket|put_bucket_policy|put_public_access_block|delete_public_access_block|put_bucket_acl|put_bucket_encryption|put_bucket_lifecycle|CreateBucketCommand|PutBucketPolicyCommand|PutBucketAclCommand)
B1-infra-in-code    (put_role_policy|attach_role_policy|put_user_policy|attach_user_policy|create_access_key|CreateRoleCommand|PutRolePolicyCommand|AttachRolePolicyCommand|CreateAccessKeyCommand)
B1-infra-in-code    (authorize_security_group_ingress|authorize_security_group_egress|create_security_group|create_vpc\(|AuthorizeSecurityGroupIngressCommand|CreateSecurityGroupCommand)
B1-infra-in-code    (put_key_policy|create_grant|schedule_key_deletion|disable_key_rotation|CreateKeyCommand|PutKeyPolicyCommand|create_log_group|put_retention_policy|delete_retention_policy|CreateLogGroupCommand|PutRetentionPolicyCommand)
B1-infra-in-code    (create_queue\(|create_topic\(|create_db_instance|create_db_cluster|create_secret\(|CreateQueueCommand|CreateTopicCommand|CreateSecretCommand|CreateFunctionCommand)
B1-infra-in-code    (aws[[:space:]]+(s3api|iam|ec2|kms|logs|rds|sqs|sns|lambda|eks|ecr|secretsmanager|wafv2|route53)[[:space:]]+(create|put|delete|update|authorize|attach|modify|schedule)|aws[[:space:]]+s3[[:space:]]+(mb|rb)[[:space:]])
B1-infra-in-code    (gcloud[[:space:]][a-z0-9 -]*[[:space:]](create|delete|update|add-iam-policy-binding|remove-iam-policy-binding|set-iam-policy)([[:space:]]|$)|gsutil[[:space:]]+(mb|rb|iam|acl|defacl)[[:space:]])
B1-infra-in-code    (\baz[[:space:]]+(group|storage|keyvault|network|role|ad|vm|aks|sql|webapp|functionapp|acr|monitor)[[:space:]][a-z0-9 -]*(create|delete|update|set|assign))
B1-infra-in-code    (kubectl[[:space:]]+(apply|create|patch|delete|edit|scale|set|replace)[[:space:]]|helm[[:space:]]+(install|upgrade|uninstall|rollback)[[:space:]])
B1-hardcoded-infra  (arn:aws[a-z-]*:[a-z0-9-]+:[a-z0-9-]*:[0-9]{12}:|[0-9]{12}\.dkr\.ecr\.|projects/[a-z][a-z0-9-]{4,28}[a-z0-9]/(locations|zones|regions|serviceAccounts)/|/subscriptions/[0-9a-f-]{36}/)
B2-public           (0\.0\.0\.0/0|::/0|"Principal"[[:space:]]*:[[:space:]]*"\*"|principals?[[:space:]]*=.*"\*"|(block_public_(acls|policy)|restrict_public_buckets|ignore_public_acls)[[:space:]]*=[[:space:]]*false|acl[[:space:]]*=[[:space:]]*"public-read|["']allUsers["']|["']allAuthenticatedUsers["']|(allow_blob_public_access|publicly_accessible|public_network_access_enabled)[[:space:]]*=[[:space:]]*true)
B3-broad-access     ("Action"[[:space:]]*:[[:space:]]*"\*"|actions[[:space:]]*=[[:space:]]*\[[[:space:]]*"\*"|"Resource"[[:space:]]*:[[:space:]]*"\*"|roles/(owner|editor)\b|AdministratorAccess|cluster-admin)
B5-image-runtime    (image:[[:space:]]*[^[:space:]]+:latest\b|FROM[[:space:]]+[^[:space:]]+:latest\b|privileged:[[:space:]]*true|--privileged\b|allowPrivilegeEscalation:[[:space:]]*true|hostNetwork:[[:space:]]*true|runAsUser:[[:space:]]*0([[:space:]]|$))
C1-secret           (AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|gh[opsu]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|glpat-[A-Za-z0-9_-]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|\bsk-[A-Za-z0-9_-]{20,}|[sr]k_live_[A-Za-z0-9]{10,}|AIza[0-9A-Za-z_-]{35}|eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.)
C1-secret           ((password|passwd|secret|api_?key|access_?key|token|private_?key)[a-z0-9_]*["']?[[:space:]]*[:=][[:space:]]*["'][^"'$\{<]{8,}["'])
C1-secret           (^[A-Z0-9_]*(PASSWORD|PASSWD|SECRET|API_?KEY|TOKEN|PRIVATE_?KEY)[A-Z0-9_]*=[^[:space:]$<\{]{8,})
C1-secret           ((mongodb(\+srv)?|postgres(ql)?|mysql|redis|amqps?)://[^:/[:space:]]+:[^@/[:space:]$\{<]+@)
C2-weak-tls         (verify[[:space:]]*=[[:space:]]*False|rejectUnauthorized[[:space:]]*:[[:space:]]*false|InsecureSkipVerify[[:space:]]*:[[:space:]]*true|NODE_TLS_REJECT_UNAUTHORIZED|ssl_verify[[:space:]]*=[[:space:]]*false|check_hostname[[:space:]]*=[[:space:]]*False|CERT_NONE|sslmode=disable|StrictHostKeyChecking[= ]no|curl[[:space:]][^|]*(--insecure|[[:space:]]-k[[:space:]])|TLSv1([._][01])?([^._0-9]|$))
C2-weak-crypto      (\bmd5\b|\bsha-?1\b|MODE_ECB|aes-[0-9]+-ecb|\b3?DES\b|\bRC4\b)
C2-encryption-off   ((encrypted|storage_encrypted|encryption_at_rest_enabled|enable_https_traffic_only|https_only)[[:space:]]*=[[:space:]]*false|kms_key_id[[:space:]]*=[[:space:]]*"")
D2-sensitive-log    ((log(ger|ging)?|console|print(ln|f)?!?|sentry|capture_?(message|exception)|track)[.(][^;]*(password|passwd|secret|token|api_?key|authorization|cookie|session_?id|ssn|card_?number|cvv|passport|date_?of_?birth|phone_?number|email_?address|req(uest)?\.(body|headers|json|form|data|params)))
D5-third-party      (api\.openai\.com|api\.anthropic\.com|generativelanguage\.googleapis|api\.mistral\.ai|api\.cohere|api\.groq\.com|api\.together\.|replicate\.com|huggingface\.co|deepgram|elevenlabs|assemblyai|datadoghq|newrelic|sentry\.io|intercom)
D7-safeguard-off    ((redact|mask|anonymi[sz]|scrub|consent)[a-z_]*["']?[[:space:]]*[:=][[:space:]]*(false|0|"off"|'off'|none|null)\b|(skip|disable|bypass|no)_?(redact|mask|consent|scrub|anonymi[sz]))
E1-injection        (pickle\.loads?\(|yaml\.load\(|shell[[:space:]]*=[[:space:]]*True|os\.system\(|\beval\(|dangerouslySetInnerHTML|\.innerHTML[[:space:]]*=|(execute|query|raw)\([[:space:]]*f["']|(SELECT|INSERT|UPDATE|DELETE)[[:space:]][^;]*["'][[:space:]]*(\+|%|\.format\())
E9-token-check      (verify_(exp|aud|iss)["']?[[:space:]]*[:=][[:space:]]*false|ignoreExpiration["']?[[:space:]]*[:=][[:space:]]*true|algorithms?["']?[[:space:]]*[:=][[:space:]]*\[?[[:space:]]*["']none["']|\bjwt\.decode\(|http_?only["']?[[:space:]]*[:=][[:space:]]*false)
E11-cross-origin    (Access-Control-Allow-Origin["']?[[:space:]]*[,:=][^;]*(req(uest)?\.|\borigin\b)|Access-Control-Allow-Credentials|\bcors\(\)|origin["']?[[:space:]]*:[[:space:]]*true|allow_origins[[:space:]]*=[[:space:]]*\[[[:space:]]*["']\*)
F1-install-source   ((curl|wget)[[:space:]][^|]*\|[[:space:]]*(sudo[[:space:]]+)?(ba|z)?sh\b|pip3?[[:space:]]+install[[:space:]][^#]*(--extra-index-url|--index-url|--trusted-host|git\+|https?://)|"[^"]+"[[:space:]]*:[[:space:]]*"(git\+|github:|\*"|latest"))
F2-gates-off        ((continue-on-error|allow_failure)[[:space:]]*:[[:space:]]*true|--no-verify|\|\|[[:space:]]*true[[:space:]]*$|skip[-_](scan|sast|security|tests?)|--exit-code[[:space:]]+0|#[[:space:]]*nosec|nosemgrep|NOSONAR|gitleaks:allow|trivy:ignore|checkov:skip|tfsec:ignore)
F3-workflow         (pull_request_target|permissions:[[:space:]]*write-all|uses:[[:space:]]*[^@[:space:]]+@(v[0-9][^[:space:]]*|[0-9]+(\.[0-9]+)*|main|master|latest|stable)([[:space:]]|$)|\$\{\{[[:space:]]*github\.(head_ref|event\.(issue|pull_request|comment|review)\.(title|body)))
G1-preticked        ((defaultChecked|checked[[:space:]]*[=:][[:space:]]*\{?["']?true)[^;]*(consent|marketing|newsletter|subscribe|opt|terms|share))
G1-preticked        (<input[^>]*[[:space:]]checked([[:space:]>=/]|$))
G2-tracking         (googletagmanager|google-analytics|gtag\(|fbq\(|connect\.facebook\.net|clarity\.ms|hotjar|fullstory|logrocket|mixpanel|@amplitude/|amplitude\.com|amplitude-js|segment\.(io|com)|posthog|fingerprintjs|sendBeacon)
G3-training         ((train|fine_?tune|finetune)[a-z_]*\(.*(user|customer|prod|conversation|transcript|message))
H5-mcp-server       (mcpServers|FastMCP\(|McpServer\(|new[[:space:]]+MCPClient|modelcontextprotocol)
H6-model-source     (trust_remote_code["']?[[:space:]]*[:=][[:space:]]*True|weights_only[[:space:]]*=[[:space:]]*False|torch\.load\(|from_pretrained\(|hf_hub_download\(|snapshot_download\()
H6-model-alias      (["'][a-z0-9./_-]*(gpt|claude|gemini|llama|mistral|model)[a-z0-9./_-]*[-:]latest["'])
EOF

# matched against removed lines only: a deleted check never shows up in a scan of what was added
read -r -d '' REMOVED_PATTERNS <<'EOF' || true
A3-check-removed    (authenticat|authoriz|permission|require_?(login|auth|role|admin|permission|user)|login_required|is_?(admin|authenticated|authorized|owner)|csrf|verif(y|ied|ication)|validat|sanitiz|escape|rate_?limit|throttle|check_?(access|owner|permission|signature|origin)|allow_?list|deny_?list|timingSafeEqual|compare_digest|hmac|audit_?log)
EOF

awk -v locs="$tmp/locs" -v text="$tmp/text" -v rlocs="$tmp/rlocs" -v rtext="$tmp/rtext" -v named="$tmp/named" '
  function count(range,   parts) {
    if (split(range, parts, ",") < 2) return 1
    return parts[2] + 0
  }
  function first(range,   parts) {
    split(range, parts, ",")
    return parts[1] + 0
  }
  old > 0 || new > 0 {
    mark = substr($0, 1, 1)
    if (mark == "+") {
      print commit file ":" line > locs; print substr($0, 2) > text
      if (link) {
        printf "%-19s %s  %s\n", "A4-symlink", commit file, "(symbolic link, do not follow) -> " substr($0, 2, 120) > named
        link = 0
      }
      if (file ~ /(^|\/)\.gitattributes$/ && $0 ~ /(diff|filter|merge)=/)
        printf "%-19s %s  %s\n", "A4-git-driver", commit file ":" line, substr($0, 2, 120) > named
      # raw control characters, and the bidirectional overrides U+202A to U+202E and U+2066 to U+2069
      if ($0 ~ /[\001-\010\013\014\016-\037\177]|\342\200[\252-\256]|\342\201[\246-\251]/)
        printf "%-19s %s  %s\n", "A4-hidden-chars", commit file ":" line, "(control or bidirectional-override characters: view with cat -v)" > named
      line++; new--
    }
    else if (mark == "-") { print commit was ":" oline > rlocs; print substr($0, 2) > rtext; oline++; old-- }
    else if (mark != "\\") { old--; new--; line++; oline++ }
    next
  }
  /^commit [0-9a-f]+/ { commit = substr($2, 1, 12) " "; next }
  /^diff --git / { link = 0; next }
  /^(new file mode|new mode) 120000$/ || /^index [0-9a-f]+\.\.[0-9a-f]+ 120000$/ { link = 1; next }
  /^--- / { was = substr($0, 5); sub(/\t.*$/, "", was); sub(/^a\//, "", was); next }
  /^\+\+\+ / {
    file = substr($0, 5); sub(/\t.*$/, "", file); sub(/^b\//, "", file)
    if (file == "/dev/null") file = was
    if (was == "/dev/null") was = file
    if (file ~ /(^|\/)\.env(\.[^\/]*)?$|\.(pem|p12|pfx|jks|keystore|tfstate)$|(^|\/)id_(rsa|dsa|ecdsa|ed25519)$|(^|\/)credentials\.json$|(^|\/)\.(npmrc|netrc|pypirc)$/ && file !~ /\.(example|sample|template|dist)$/)
      printf "%-19s %s  %s\n", "C1-secret-file", commit file, "(file that usually holds secrets)" > named
    next
  }
  /^@@ / {
    split($0, hunk, " ")
    old = count(substr(hunk[2], 2)); new = count(substr(hunk[3], 2))
    oline = first(substr(hunk[2], 2)); line = first(substr(hunk[3], 2))
  }
' "$tmp/diff"
touch "$tmp/locs" "$tmp/text" "$tmp/rlocs" "$tmp/rtext" "$tmp/named"

# match <patterns> <file of lines>: prints "line-number<TAB>rule" for every hit, in line order
match() {
  local rule rx status
  while read -r rule rx; do
    [[ -z "$rule" ]] && continue
    status=0
    grep -aEin -- "$rx" "$2" > "$tmp/match" || status=$?
    if (( status > 1 )); then
      echo "scan_diff: pattern for $rule did not compile" >&2
      exit 2
    fi
    awk -F: -v rule="$rule" '{ printf "%s\t%s\n", $1, rule }' "$tmp/match"
  done <<< "$1" | sort -t "$(printf '\t')" -k1,1n -k2,2 -u
}
match "$PATTERNS" "$tmp/text" > "$tmp/leads"
match "$REMOVED_PATTERNS" "$tmp/rtext" > "$tmp/rleads"

{
  cat "$tmp/named"
  awk -F '\t' -v locs="$tmp/locs" -v text="$tmp/text" '
    BEGIN {
      while ((getline entry < locs) > 0) loc[++n] = entry
      n = 0
      while ((getline entry < text) > 0) added[++n] = entry
    }
    {
      shown = added[$1]; sub(/^[ \t]+/, "", shown)
      if ($2 ~ /^C1-secret/) shown = "(value not shown)"
      printf "%-19s %s  %s\n", $2, loc[$1], substr(shown, 1, 160)
    }' "$tmp/leads"
  # a removed line that comes back unchanged elsewhere in the change was moved, not removed
  awk -F '\t' -v locs="$tmp/rlocs" -v text="$tmp/rtext" -v kept="$tmp/text" '
    function trimmed(value) { gsub(/^[ \t]+|[ \t]+$/, "", value); return value }
    BEGIN {
      while ((getline entry < locs) > 0) loc[++n] = entry
      n = 0
      while ((getline entry < text) > 0) removed[++n] = entry
      while ((getline entry < kept) > 0) still[trimmed(entry)] = 1
    }
    {
      shown = trimmed(removed[$1])
      if (!(shown in still)) printf "%-19s %s  %s\n", $2, loc[$1], "(removed) " substr(shown, 1, 150)
    }' "$tmp/rleads"
} > "$tmp/out"

# added lines are attacker-chosen text: keep their control characters out of terminals and CI logs
tr -d '\000-\010\013-\037\177' < "$tmp/out"

leads=$(wc -l < "$tmp/out")
if (( leads > 0 )); then
  echo "-- $((leads)) lead(s). Read each in context before deciding." >&2
  exit 1
fi
echo "-- no pattern hits (the full review still applies)" >&2
