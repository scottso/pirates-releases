#!/bin/bash
# Can the token GH_TOKEN put files on the releases of PIRATES64 (owner/repo)? Only reads: the account's access to the repository, and the
# token's own scopes and expiry date, which GitHub sends as headers. Prints nothing of the token. Exit 1 if it cannot.
set -euo pipefail
: "${PIRATES64:?}"
die() { echo "::error::PIRATES64_TOKEN $*. Make a classic token with only the public_repo scope and store it: gh secret set PIRATES64_TOKEN --env signing -R ${GITHUB_REPOSITORY:-<this repository>}"; exit 1; }
[ -n "${GH_TOKEN:-}" ] || die "is not set"
out=$(gh api -i "repos/$PIRATES64" 2>/dev/null | tr -d '\r') || die "cannot read $PIRATES64 (expired or revoked?)"
header() { sed -n '/^$/q;p' <<<"$out" | grep -i "^$1:" | head -1 | cut -d: -f2- | sed 's/^ *//' || true; }
[ "$(sed '1,/^$/d' <<<"$out" | jq -r .permissions.push)" = true ] || die "belongs to an account without write access to $PIRATES64"
scopes=$(header x-oauth-scopes)
case ",${scopes// /}," in *,public_repo,*|*,repo,*) ;; *) die "lacks the public_repo scope (it has: ${scopes:-none})";; esac
[ "$scopes" = public_repo ] || echo "::warning::PIRATES64_TOKEN has more scopes than public_repo, which is all it needs: $scopes"
until=$(header github-authentication-token-expiration)
echo "::notice::PIRATES64_TOKEN can write to $PIRATES64; expires: ${until:-never}"
