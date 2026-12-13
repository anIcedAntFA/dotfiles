#!/usr/bin/env bash
# Allowlist check for git author/committer emails (lefthook pre-commit, pre-push).
#
# An email passes if it is the personal address from chezmoi data ({{ .email }})
# or ends in @users.noreply.github.com (or is GitHub's own noreply@github.com,
# the committer of web-UI merges). It is an allowlist on purpose: no
# company domain has to be written down in this public repo.
#
#   check-git-email.sh commit   # the identity about to author/commit
#   check-git-email.sh push     # every commit in the pushed ranges (stdin from git)
#
# Fails closed: no chezmoi, or no email from it, is an error. Prints only the
# offending commit and a short reason, never the address itself.
set -euo pipefail

mode=${1:-}
noreply='@users.noreply.github.com'

personal=$(chezmoi execute-template '{{ .email }}' 2>/dev/null || true)
if [ -z "$personal" ]; then
	echo "check-git-email: cannot read the personal email from chezmoi data (fail closed)" >&2
	exit 1
fi

allowed() {
	[ "$1" = "$personal" ] || [ "$1" = noreply@github.com ] || [[ $1 == *"$noreply" ]]
}

bad=0

check_ident() { # <label> <email>
	if ! allowed "$2"; then
		echo "check-git-email: $1 email is not in the allowlist" >&2
		bad=1
	fi
}

ident_email() { # "Name <email> ts tz" -> email
	local s=${1#*<}
	echo "${s%%>*}"
}

case "$mode" in
commit)
	check_ident "author" "$(ident_email "$(git var GIT_AUTHOR_IDENT)")"
	check_ident "committer" "$(ident_email "$(git var GIT_COMMITTER_IDENT)")"
	;;
push)
	zero=0000000000000000000000000000000000000000
	while read -r _ local_sha _ remote_sha; do
		[ "$local_sha" = "$zero" ] && continue # branch deletion
		if [ "$remote_sha" = "$zero" ]; then
			range=("$local_sha" --not --remotes) # new branch: commits on no remote ref
		else
			range=("$remote_sha..$local_sha")
		fi
		while read -r sha ae ce; do
			allowed "$ae" || {
				echo "check-git-email: commit ${sha:0:12}: author email is not in the allowlist" >&2
				bad=1
			}
			allowed "$ce" || {
				echo "check-git-email: commit ${sha:0:12}: committer email is not in the allowlist" >&2
				bad=1
			}
		done < <(git log --format='%H %ae %ce' "${range[@]}")
	done
	;;
*)
	echo "usage: check-git-email.sh commit|push" >&2
	exit 2
	;;
esac

exit "$bad"
