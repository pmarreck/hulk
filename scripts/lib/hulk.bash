# Shared helpers for Hulk's tools. Source it; it defines functions and HULK_HOME only.
# Every external program can be swapped through an environment variable, so the tests
# use fakes and never reach a live Herdr server or a real inbox.

HULK_TOOL_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
HULK_HOME=${HULK_HOME:-$HULK_TOOL_ROOT}
if [[ -f $HULK_TOOL_ROOT/lib/hulk-site.bash ]]; then
	. "$HULK_TOOL_ROOT/lib/hulk-site.bash"
fi

hulk_die() { # message [status]
	printf '%s: %s\n' "${0##*/}" "$1" >&2
	exit "${2:-1}"
}

# A project path or a bare name under ~/Code -> its canonical git top level.
hulk_project_root() {
	local p=$1
	case $p in */* | . | ..) ;; *) p=${HULK_CODE:-$HOME/Code}/$p ;; esac
	[[ -d $p ]] || return 1
	(cd "$p" && git rev-parse --show-toplevel) 2>/dev/null
}

# llmsend's note writer: HULK_WRITE_NOTE, the packaged command, or the checkout's script.
hulk_write_note() {
	local w=${HULK_WRITE_NOTE:-}
	[[ -n $w ]] || w=$(command -v llmsend-write-note 2>/dev/null) || w=''
	[[ -n $w || ! -x $HOME/Code/llmsend/skills/llmsend/scripts/write-note ]] || w=$HOME/Code/llmsend/skills/llmsend/scripts/write-note
	[[ -n $w ]] || hulk_die "cannot find llmsend's write-note (set HULK_WRITE_NOTE)"
	"$w" "$@"
}

# Same directory, or inside it, after resolving symlinks.
hulk_within() { # candidate dir
	local c d
	[[ -d $1 && -d $2 ]] || return 1
	c=$(cd "$1" && pwd -P) || return 1
	d=$(cd "$2" && pwd -P) || return 1
	[[ $c == "$d" || $c == "$d"/* ]]
}

# Is something live in DIR that a branch must not move under? Asks herdr-core and the
# Herdr TUI. Any program but a bare shell counts, including one herdr-core cannot name (a
# person in an editor is as good a reason as an agent). Prints where ("herdr-core tN" or
# "Herdr TUI PANE") and returns 0 when one is, or when herdr-core is installed but cannot
# answer (its agents may still be running); returns 1 when none is. With "named", only a
# terminal running a named agent counts: that finds an agent to wake.
hulk_live_agent() { # dir [named]
	local dir=$1 named=${2:-} listing addr cwd hc=${HULK_HC:-hc} herdr=${HULK_HERDR:-herdr} hc_unanswered=0
	if listing=$("$hc" ls --json 2>/dev/null); then
		while IFS=$'\t' read -r addr cwd; do
			hulk_within "$cwd" "$dir" && { printf 'herdr-core %s\n' "$addr"; return 0; }
		done < <(jq -r --arg named "$named" '.terminals[]? | select(.state == "live")
			| select(if .agent == null then $named == ""
				else (.agent | IN("bash", "zsh", "sh", "fish", "dash", "nu") | not) end)
			| [.address, (.cwd // "")] | @tsv' <<<"$listing" 2>/dev/null)
	elif command -v "$hc" >/dev/null 2>&1; then
		hc_unanswered=1
	fi
	if listing=$("$herdr" agent list 2>/dev/null); then
		while IFS=$'\t' read -r addr cwd; do
			hulk_within "$cwd" "$dir" && { printf 'Herdr TUI %s\n' "$addr"; return 0; }
		done < <(jq -r '.result.agents[]? | [(.pane_id // "?"), (.cwd // "")] | @tsv' <<<"$listing" 2>/dev/null)
	fi
	if ((hc_unanswered)); then
		printf 'herdr-core (unanswered; assumed live)\n'
		return 0
	fi
	return 1
}

# The next pending-fix number for a repository: one above every number used by its
# refs/hulk/pending/*/N refs and its bugfixN.diff files, so files and refs pair up.
hulk_next_fix_number() { # repo
	local repo=$1 max=0 n f
	while IFS= read -r n; do
		n=${n##*/}
		[[ $n =~ ^[0-9]+$ ]] && ((n > max)) && max=$n
	done < <(git -C "$repo" for-each-ref --format='%(refname)' refs/hulk/pending/)
	for f in "$repo"/bugfix*.diff; do
		[[ -e $f ]] || continue
		n=${f##*/bugfix}; n=${n%.diff}
		[[ $n =~ ^[0-9]+$ ]] && ((n > max)) && max=$n
	done
	printf '%s\n' "$((max + 1))"
}

# Append one JSON record to the ledger.
hulk_ledger_add() { # json
	printf '%s\n' "$1" >>"$HULK_HOME/ledger.jsonl"
}

# Is DIR one of the always-pending shared/system repositories (matched by canonical path,
# resolving symlinks, never by basename)? Prints the matched canonical path and returns 0
# when it is; returns 1 otherwise. Set HULK_ALWAYS_PENDING (colon-separated) to override
# optional site defaults.
hulk_always_pending() { # dir
	local dir=$1 entry canon
	local -a entries=()
	if [[ -n ${HULK_ALWAYS_PENDING+set} ]]; then
		IFS=: read -r -a entries <<<"$HULK_ALWAYS_PENDING"
	elif declare -F hulk_site_pending_paths >/dev/null; then
		while IFS= read -r entry; do entries+=("$entry"); done < <(hulk_site_pending_paths)
	fi
	for entry in "${entries[@]}"; do
		[[ -n $entry ]] || continue
		if hulk_within "$dir" "$entry"; then
			canon=$(cd "$entry" && pwd -P) || canon=$entry
			printf '%s\n' "$canon"
			return 0
		fi
	done
	return 1
}

# Map a project path to the inbox directory and recipient that own its pending fix notes,
# printed as two tab-separated fields: INBOX<TAB>RECIPIENT. Defaults to "$project/inbox"
# and "$(basename "$project")". Special routes match by canonical path (resolving symlinks,
# never basename). Set HULK_OWNER_INBOXES (colon-separated PATH=INBOX=RECIPIENT entries)
# to override the default table in tests.
hulk_owner_inbox() { # project
	local project=$1 entry route_path route_inbox route_recipient rest
	local -a entries=()
	if [[ -n ${HULK_OWNER_INBOXES+set} ]]; then
		IFS=: read -r -a entries <<<"$HULK_OWNER_INBOXES"
	elif declare -F hulk_site_owner_routes >/dev/null; then
		while IFS= read -r entry; do entries+=("$entry"); done < <(hulk_site_owner_routes)
	fi
	for entry in "${entries[@]}"; do
		[[ -n $entry ]] || continue
		route_path=${entry%%=*}
		rest=${entry#*=}
		[[ $rest != "$entry" && $rest == *=* ]] || continue
		route_inbox=${rest%=*}
		route_recipient=${rest##*=}
		[[ -n $route_path && -n $route_inbox && -n $route_recipient ]] || continue
		if hulk_within "$project" "$route_path"; then
			printf '%s\t%s\n' "$route_inbox" "$route_recipient"
			return 0
		fi
	done
	printf '%s\t%s\n' "$project/inbox" "$(basename "$project")"
}

# Convert an ISO-8601 timestamp (as produced by date -Iseconds) to Unix epoch seconds.
hulk_iso_to_epoch() { # iso-timestamp
	local iso=$1 out bsd
	[[ -n $iso ]] || return 1
	if out=$(date -d "$iso" +%s 2>/dev/null) && [[ $out =~ ^[0-9]+$ ]]; then
		printf '%s\n' "$out"
		return 0
	fi
	# BSD date (macOS): normalize trailing Z or +-HH:MM to +-HHMM.
	if [[ $iso =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})Z$ ]]; then
		bsd="${BASH_REMATCH[1]}+0000"
	elif [[ $iso =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})([+-][0-9]{2}):([0-9]{2})$ ]]; then
		bsd="${BASH_REMATCH[1]}${BASH_REMATCH[2]}${BASH_REMATCH[3]}"
	else
		bsd=$iso
	fi
	if out=$(date -j -f '%Y-%m-%dT%H:%M:%S%z' "$bsd" +%s 2>/dev/null) && [[ $out =~ ^[0-9]+$ ]]; then
		printf '%s\n' "$out"
		return 0
	fi
	return 1
}

# Email the configured owner via post (or HULK_POST in tests). On failure prints a reason to
# stderr and returns nonzero so callers can report why and retry on the next audit.
hulk_email_owner() { # subject body
	local subject=$1 body=$2 post=${HULK_POST:-post} err rc
	if ! command -v "$post" >/dev/null 2>&1; then
		printf 'post command not found (%s)\n' "$post" >&2
		return 127
	fi
	if err=$("$post" to "$HULK_MAIL_TO" --as hulk --subject "$subject" --body "$body" --yes 2>&1); then
		return 0
	else
		rc=$?
		err=${err//$'\r'/ }
		err=${err//$'\n'/; }
		err=${err#"${err%%[![:space:]]*}"}
		err=${err%"${err##*[![:space:]]}"}
		[[ -n $err ]] || err="exit $rc"
		printf '%s\n' "$err" >&2
		return "$rc"
	fi
}
