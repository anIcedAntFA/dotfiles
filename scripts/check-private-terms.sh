#!/usr/bin/env bash
# Refuse company terms in what gets committed to this public repo (lefthook
# pre-commit, commit-msg, pre-push).
#
# The terms are the list `privateTerms` in chezmoi data, so none of them is
# written down here. Matching is fixed-string and case-insensitive.
#
#   check-private-terms.sh commit          # staged added lines and file names
#   check-private-terms.sh message <file>  # the commit message being written
#   check-private-terms.sh push            # every pushed commit and ref name (stdin from git)
#   check-private-terms.sh tree            # all tracked files, for a one-off scan
#
# Fails closed: no chezmoi, or no list from it, is an error; an empty list passes.
# Prints only where the hit is (file:line, commit, message line), never the term
# or the line. A file or branch name that holds a term is not printed either.
# CI cannot run this check: it has no chezmoi data.
set -euo pipefail

usage() {
	echo "usage: check-private-terms.sh commit|message <file>|push|tree" >&2
	exit 2
}

die() {
	echo "check-private-terms: $* (fail closed)" >&2
	exit 1
}

mode=${1:-}
case "$mode" in
commit | push | tree) [ $# -eq 1 ] || usage ;;
message) [ $# -eq 2 ] || usage ;;
*) usage ;;
esac

# Hooks may run in the C locale, where case folding stops at ASCII.
utf8=
for loc in C.UTF-8 en_US.UTF-8; do
	if [ "$(LC_ALL=$loc locale charmap 2>/dev/null)" = UTF-8 ]; then
		utf8=$loc
		break
	fi
done
[ -n "$utf8" ] || die "no UTF-8 locale"
export LC_ALL=$utf8

# The terms reach grep through a private file, never a command line (ps).
tmp=$(mktemp -d) || die "cannot create a temporary directory"
trap 'rm -rf "$tmp"' EXIT

command -v chezmoi >/dev/null || die "chezmoi is not installed"
# chezmoi's stderr is dropped: a config parse error can quote the offending line.
data=$(chezmoi execute-template '{{ if not (hasKey . "privateTerms") }}nokey
{{- else if not (kindIs "slice" .privateTerms) }}notlist
{{- else }}ok{{ range .privateTerms }}
{{- if or (not (kindIs "string" .)) (contains "\n" (toString .)) }}{{ fail "bad term" }}{{ end }}{{ "\n" }}={{ . }}
{{- end }}{{ end }}' 2>/dev/null) || die "chezmoi cannot read privateTerms"
case "${data%%$'\n'*}" in
ok) ;;
nokey) die "no privateTerms in chezmoi data" ;;
notlist) die "privateTerms in chezmoi data is not a list" ;;
*) die "unexpected output from chezmoi" ;;
esac

: >"$tmp/terms"
while IFS= read -r line; do
	[[ $line == =* ]] || continue
	term=${line#=}
	# A blank term would match everything.
	[[ $term =~ [^[:space:]] ]] || continue
	printf '%s\n' "$term" >>"$tmp/terms"
done <<<"$data"
[ -s "$tmp/terms" ] || exit 0

bad=0

report() {
	echo "check-private-terms: $1" >&2
	bad=1
}

# has_term <string>
has_term() {
	local rc=0
	printf '%s\n' "$1" >"$tmp/one"
	grep -q -a -i -F -f "$tmp/terms" "$tmp/one" || rc=$?
	[ "$rc" -le 1 ] || die "grep failed"
	return "$rc"
}

# report_lines <label> <file> [file of real line numbers]: report each matching line.
report_lines() {
	local label=$1 file=$2 rc=0 n
	local -a numbers=()
	[ $# -lt 3 ] || mapfile -t numbers <"$3"
	grep -n -a -i -F -f "$tmp/terms" "$file" >"$tmp/raw" || rc=$?
	[ "$rc" -le 1 ] || die "grep failed"
	cut -d: -f1 <"$tmp/raw" >"$tmp/hits"
	while read -r n; do
		[ $# -lt 3 ] || n=${numbers[n - 1]}
		report "$label$n"
	done <"$tmp/hits"
}

# Plumbing-safe git: no replace refs, literal paths, unquoted non-ASCII.
g() {
	git --no-replace-objects --literal-pathspecs -c core.quotePath=false "$@"
}

# Independent of the user's diff configuration. --text: binary files count too.
diff_opts=(--no-ext-diff --no-textconv --no-color --no-renames --text --unified=0
	--inter-hunk-context=0 --src-prefix=a/ --dst-prefix=b/ --submodule=short)

# Split one file's patch into added lines ($tmp/content) and their line numbers
# ($tmp/numbers). Hunk line counts keep an added "++ b/x" from reading as a header.
added_lines() { # <patch>
	: >"$tmp/content"
	: >"$tmp/numbers"
	LC_ALL=C awk -v content="$tmp/content" -v numbers="$tmp/numbers" '
		old <= 0 && new <= 0 {
			if (/^@@ /) {
				split($2, o, ",")
				old = (2 in o) ? o[2] + 0 : 1
				split($3, n, ",")
				new = (2 in n) ? n[2] + 0 : 1
				line = substr(n[1], 2) + 0
			}
			next
		}
		/^\\/ { next }
		/^\+/ { print substr($0, 2) > content; print line > numbers; line++; new--; next }
		/^-/ { old--; next }
		{ old--; new--; line++ }
	' "$1"
}

# scan_name <prefix> <index> <name>: sets $label, which never contains a term.
scan_name() {
	if has_term "$3"; then
		label="$1file #$2"
		report "${1}file name: file #$2 (name withheld)"
	elif [[ $3 == *[[:cntrl:]]* ]]; then
		label="$1$(printf '%q' "$3")"
	else
		label="$1$3"
	fi
}

# scan_changes <prefix> <names command...> -- <patch command...>
scan_changes() {
	local prefix=$1 i=0 name label
	local -a list=() names=()
	shift
	while [ "$1" != -- ]; do
		list+=("$1")
		shift
	done
	shift
	"${list[@]}" >"$tmp/names"
	mapfile -d '' -t names <"$tmp/names"
	for name in "${names[@]}"; do
		i=$((i + 1))
		scan_name "$prefix" "$i" "$name"
		"$@" -- "$name" >"$tmp/patch"
		added_lines "$tmp/patch"
		report_lines "$label:" "$tmp/content" "$tmp/numbers"
	done
}

scan_commit() { # <sha>
	local sha=$1 short=${1:0:12} parents
	local -a merge
	g log -1 --no-show-signature --format=%B "$sha" >"$tmp/message"
	report_lines "commit $short: message line " "$tmp/message"

	parents=$(g rev-list --parents -n 1 "$sha")
	read -r -a merge <<<"$parents"
	case ${#merge[@]} in
	1 | 2)
		scan_changes "commit $short: " \
			g diff-tree -r --root --no-commit-id --name-only -z --no-renames --diff-filter=d "$sha" -- \
			g diff-tree -r --root --no-commit-id -p "${diff_opts[@]}" "$sha"
		return
		;;
	# The remerge diff shows what the merge itself added (conflict resolutions).
	3) merge=(--remerge-diff) ;;
	# git cannot remerge an octopus.
	*) merge=(--diff-merges=first-parent) ;;
	esac
	scan_changes "commit $short: " \
		g show --format= --no-show-signature "${merge[@]}" --name-only -z --no-renames --diff-filter=d "$sha" -- \
		g show --format= --no-show-signature "${merge[@]}" -p "${diff_opts[@]}" "$sha"
}

case "$mode" in
commit)
	base=$(git rev-parse -q --verify HEAD) || base=$(git hash-object -t tree /dev/null)
	scan_changes "" \
		g diff-index --cached --name-only -z --no-renames --diff-filter=d "$base" -- \
		g diff-index --cached -p "${diff_opts[@]}" "$base"
	;;
message)
	[ -f "$2" ] && [ -r "$2" ] || die "cannot read the commit message file"
	comment=$(git config --get core.commentString || git config --get core.commentChar || true)
	[ -n "$comment" ] && [ "$comment" != auto ] || comment='#'
	scissors="$comment ------------------------ >8 ------------------------"
	# Comment lines are blanked, not removed, so line numbers still match the file.
	while IFS= read -r line || [ -n "$line" ]; do
		[ "$line" != "$scissors" ] || break
		[[ $line != "$comment"* ]] || line=
		printf '%s\n' "$line"
	done <"$2" >"$tmp/message"
	report_lines "message line " "$tmp/message"
	;;
push)
	mapfile -t refs
	i=0
	for ref in "${refs[@]}"; do
		i=$((i + 1))
		read -r local_ref local_sha remote_ref remote_sha <<<"$ref"
		[ -n "$remote_sha" ] || die "unexpected pre-push input"
		[[ ! $local_sha =~ ^0+$ ]] || continue # branch deletion

		if has_term "$local_ref"; then
			report "branch name: local ref of pushed ref #$i, at ${local_sha:0:12} (name withheld)"
		fi
		if has_term "$remote_ref"; then
			report "branch name: remote ref of pushed ref #$i, at ${local_sha:0:12} (name withheld)"
		fi

		# An annotated tag carries a message of its own.
		object=$local_sha
		type=$(g cat-file -t "$object")
		while [ "$type" = tag ]; do
			g cat-file tag "$object" >"$tmp/tag"
			sed '1,/^$/d' "$tmp/tag" >"$tmp/message"
			report_lines "tag ${object:0:12}: message line " "$tmp/message"
			object=$(sed -n '1s/^object //p' "$tmp/tag")
			type=$(g cat-file -t "$object")
		done

		# A new branch, or a remote tip never fetched: commits on no remote ref.
		if [[ ! $remote_sha =~ ^0+$ ]] && g cat-file -e "$remote_sha^{commit}" 2>/dev/null; then
			range=("$remote_sha..$local_sha")
		else
			range=("$local_sha" --not --remotes)
		fi
		g rev-list "${range[@]}" -- >"$tmp/commits"
		mapfile -t commits <"$tmp/commits"
		for sha in "${commits[@]}"; do
			scan_commit "$sha"
		done
	done
	;;
tree)
	top=$(git rev-parse --show-toplevel)
	cd "$top"
	g ls-files -z >"$tmp/names"
	mapfile -d '' -t names <"$tmp/names"
	i=0
	for name in "${names[@]}"; do
		i=$((i + 1))
		scan_name "" "$i" "$name"
		if [ -L "$name" ]; then
			readlink -- "$name" >"$tmp/content"
		elif [ -f "$name" ]; then
			cat -- "$name" >"$tmp/content"
		elif [ -d "$name" ]; then
			continue # submodule
		else
			g cat-file blob ":$name" >"$tmp/content" # not in the working tree
		fi
		report_lines "$label:" "$tmp/content"
	done
	;;
esac

exit "$bad"
