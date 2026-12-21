#!/usr/bin/env bash
# Run bump-minimum-dependencies with the action's inputs.
#
# Inputs are read only from INPUT_* environment variables set in action.yml.
# An option is passed to the CLI only when its input is set, so that settings in
# the [tool.bump-minimum-dependencies] table of pyproject.toml are not overridden.

set -euo pipefail

args=()

add_scalar() {  # add_scalar <option> <value>
  if [[ -n "$2" ]]; then
    args+=("$1" "$2")
  fi
}

add_list() {  # add_list <option> <newline-separated values>
  local line
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    if [[ -n "$line" ]]; then
      args+=("$1" "$line")
    fi
  done <<< "$2"
}

add_flag() {  # add_flag <option> <true|false>
  case "$2" in
    true) args+=("$1") ;;
    false | "") ;;
    *)
      echo "::error::Input for $1 must be 'true' or 'false', not '$2'."
      exit 2
      ;;
  esac
}

add_scalar --pyproject-file "${INPUT_PYPROJECT_FILE:-}"
add_scalar --drop-months "${INPUT_DROP_MONTHS:-}"
add_scalar --cooldown-months "${INPUT_COOLDOWN_MONTHS:-}"
add_scalar --verbosity "${INPUT_VERBOSITY:-}"

add_list --only-package "${INPUT_ONLY_PACKAGE:-}"
add_list --skip-package "${INPUT_SKIP_PACKAGE:-}"
add_list --only-extra "${INPUT_ONLY_EXTRA:-}"
add_list --skip-extra "${INPUT_SKIP_EXTRA:-}"
add_list --only-group "${INPUT_ONLY_GROUP:-}"
add_list --skip-group "${INPUT_SKIP_GROUP:-}"
add_list --wheel-platform "${INPUT_WHEEL_PLATFORM:-}"

add_flag --no-config "${INPUT_NO_CONFIG:-}"
add_flag --no-core "${INPUT_NO_CORE:-}"
add_flag --no-extras "${INPUT_NO_EXTRAS:-}"
add_flag --no-groups "${INPUT_NO_GROUPS:-}"
add_flag --dry-run "${INPUT_DRY_RUN:-}"
add_flag --lock "${INPUT_LOCK:-}"
add_flag --bump-markers "${INPUT_BUMP_MARKERS:-}"
add_flag --require-wheels "${INPUT_REQUIRE_WHEELS:-}"
add_flag --free-threaded "${INPUT_FREE_THREADED:-}"

version="${INPUT_VERSION:-}"
if [[ -z "$version" ]]; then
  echo "::error::Input 'version' must not be empty."
  exit 2
fi
if [[ "$version" == latest ]]; then
  package="bump-minimum-dependencies@latest"
else
  # Earlier versions ignore the configuration table and lack options such as --no-core.
  if [[ ! "$version" =~ ^([0-9]+)\.([0-9]+)(\.|$) ]] ||
    (( 10#${BASH_REMATCH[1]} == 0 && 10#${BASH_REMATCH[2]} < 6 )); then
    echo "::error::Input 'version' must be 'latest' or a version of bump-minimum-dependencies that is 0.6.0 or later, not '$version'."
    exit 2
  fi
  package="bump-minimum-dependencies==$version"
fi

cd "${INPUT_WORKING_DIRECTORY:-.}"

pyproject="${INPUT_PYPROJECT_FILE:-pyproject.toml}"
lockfile="$(dirname -- "$pyproject")/uv.lock"
tmp="$(mktemp -d)"

# Keep copies so the changes can be reported without relying on git.
[[ -f "$pyproject" ]] && cp -- "$pyproject" "$tmp/pyproject.toml"
[[ -f "$lockfile" ]] && cp -- "$lockfile" "$tmp/uv.lock"

# ${args[@]+...} avoids an unbound-variable error for an empty array in bash < 4.4.
echo "Running: uvx --python 3.14 $package ${args[*]+${args[*]}}"
status=0
uvx --python 3.14 "$package" ${args[@]+"${args[@]}"} | tee "$tmp/stdout" || status=$?

# The diff covers only pyproject.toml: a uv.lock diff can be too long for a pull
# request body.
diff_text=""
if [[ -f "$tmp/pyproject.toml" && -f "$pyproject" ]]; then
  # Compare without carriage returns: on Windows, the checkout can have CRLF line
  # endings that uv rewrites as LF, which would make every line differ.
  tr -d '\r' < "$tmp/pyproject.toml" > "$tmp/pyproject.old"
  tr -d '\r' < "$pyproject" > "$tmp/pyproject.new"
  diff_text="$(diff -u --label "a/$pyproject" --label "b/$pyproject" -- "$tmp/pyproject.old" "$tmp/pyproject.new" || true)"
  if [[ -n "$diff_text" ]]; then
    diff_text+=$'\n'
  fi
fi

lock_changed=false
if [[ -f "$tmp/uv.lock" && -f "$lockfile" ]] && ! cmp -s -- "$tmp/uv.lock" "$lockfile"; then
  lock_changed=true
fi

changed=false
if [[ -n "$diff_text" || "$lock_changed" == true ]]; then
  changed=true
fi

# Markdown describing the changes, for the job summary and the pr-body output.
changes_md=""
if [[ "$changed" == true ]]; then
  if [[ -n "$diff_text" ]]; then
    changes_md+=$'```diff\n'"$diff_text"$'```\n'
  fi
  if [[ "$lock_changed" == true ]]; then
    [[ -z "$changes_md" ]] || changes_md+=$'\n'
    changes_md+="\`${lockfile#./}\` was also updated."$'\n'
  fi
fi

pr_body=""
if [[ "$changed" == true ]]; then
  # Report the version that ran, which matters when the version input is "latest".
  ran_version="$(uvx --python 3.14 "$package" --version 2>/dev/null | awk '{print $NF}' || true)"
  pr_body="Bump the minimum versions of dependencies with [bump-minimum-dependencies](https://github.com/heliophysicsPy/bump-minimum-dependencies)${ran_version:+ $ran_version}."$'\n\n'"$changes_md"
fi

write_multiline_output() {  # write_multiline_output <name> <value>
  local delimiter
  delimiter="EOF_$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
  echo "$1<<$delimiter"
  printf '%s' "$2"
  [[ "$2" == *$'\n' ]] || echo
  echo "$delimiter"
}

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  {
    echo "changed=$changed"
    write_multiline_output diff "$diff_text"
    write_multiline_output pr-body "$pr_body"
  } >> "$GITHUB_OUTPUT"
fi

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "## Bump minimum dependencies"
    echo
    if (( status != 0 )); then
      echo "bump-minimum-dependencies failed with exit code $status."
    elif [[ "${INPUT_DRY_RUN:-}" == true ]]; then
      echo "Dry run: commands that would be run:"
      echo
      echo '```sh'
      cat "$tmp/stdout"
      echo '```'
    elif [[ "$changed" == true ]]; then
      printf '%s' "$changes_md"
    else
      echo "No minimum versions were bumped."
    fi
  } >> "$GITHUB_STEP_SUMMARY"
fi

rm -rf -- "$tmp"
exit "$status"
