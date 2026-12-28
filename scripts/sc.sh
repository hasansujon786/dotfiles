#!/bin/bash
export CLR_RESET='\033[1;0m'
export STL_BOLD='\033[1;1m'
export CLR_RED='\033[0;31m'
export CLR_GREEN='\033[0;32m'
export CLR_BLUE='\033[0;34m'

msg() {
	printf "${CLR_BLUE}${STL_BOLD}::${CLR_RESET} ${STL_BOLD}%s${CLR_RESET}\n" "$1"
	shift
	for i in "$@"; do
		printf " ${CLR_BLUE}${STL_BOLD}|${CLR_RESET} ${STL_BOLD}%s${CLR_RESET}\n" "$i"
	done
}

die() {
	printf "${CLR_RED}${STL_BOLD}error:${CLR_RESET} ${STL_BOLD}%s${CLR_RESET}\n" "$1"
	shift
	for i in "$@"; do
		printf "     ${CLR_RED}${STL_BOLD}|${CLR_RESET} ${STL_BOLD}%s${CLR_RESET}\n" "$i"
	done
	exit 1
}

detect_runner() {
	# Optional: honor explicit packageManager field first if present
	local pkg_manager
	pkg_manager=$(jq -r '.packageManager // empty' ./package.json 2>/dev/null)
	case "$pkg_manager" in
	bun@*)
		echo "bun"; return
		;;
	pnpm@*)
		echo "pnpm"; return
		;;
	yarn@*)
		echo "yarn"; return
		;;
	npm@*)
		echo "npm"; return
		;;
	deno@*)
		echo "deno"; return
		;;
	esac

	# Lockfile-based detection (most specific first)
	if [[ -f ./bun.lock || -f ./bun.lockb ]]; then
		echo "bun"
	elif [[ -f ./pnpm-lock.yaml ]]; then
		echo "pnpm"
	elif [[ -f ./yarn.lock ]]; then
		echo "yarn"
	elif [[ -f ./deno.lock ]]; then
		echo "deno"
	elif [[ -f ./package-lock.json || -f ./npm-shrinkwrap.json ]]; then
		echo "npm"
	else
		echo "npm"
	fi
}

run_script() {
	local runner="$1"
	local script="$2"
	shift 2

	case "$runner" in
	bun) exec bun run "$script" "$@" ;;
	pnpm) exec pnpm run "$script" "$@" ;;
	yarn) exec yarn run "$script" "$@" ;;
	deno) exec deno task "$script" "$@" ;;
	npm) exec npm run "$script" "$@" ;;
	*) die "unsupported runner: $runner" ;;
	esac
}

[[ -f ./package.json ]] || die "no package.json"
command -v jq >/dev/null 2>&1 || die "jq is required"
command -v fzf >/dev/null 2>&1 || die "fzf is required"

runner=$(detect_runner)
command -v "$runner" >/dev/null 2>&1 || die "$runner is not installed or not in PATH"

msg "using $runner"

script=$(<package.json jq -r '.scripts // {} | keys[]' | sort | fzf --border-label='Script Commands') || exit 0
[[ -n "$script" ]] || exit 0

run_script "$runner" "$script" "$@"
