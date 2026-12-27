#!/usr/bin/env bash

set -e

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

invoke_git() {
    if ! git "$@"; then
        fail "Git failed: git $*"
    fi
}

shopt -s extglob
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$script_dir" || fail "Could not change to the script directory."

if ! git_root="$(git rev-parse --show-toplevel 2>/dev/null)" || [[ -z "$git_root" ]]; then
    fail "This script must be run inside a Git repository."
fi

package_path="$script_dir/package.json"
if [[ ! -f "$package_path" ]]; then
    fail "package.json was not found at $package_path"
fi

if ! command -v node >/dev/null 2>&1; then
    fail "Node.js is required to validate and update package.json."
fi

read -r -p "Enter the new package version (SemVer): " new_version
new_version="${new_version##+([[:space:]])}"
new_version="${new_version%%+([[:space:]])}"

if ! node - "$package_path" "$new_version" <<'NODE'
const fs = require('node:fs');
const packagePath = process.argv[2];
const newVersion = process.argv[3];
const semVerPattern = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*)(?:\.(?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*))*))?(?:\+([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$/;

if (!semVerPattern.test(newVersion)) {
  console.error(`Invalid SemVer version '${newVersion}'. Use MAJOR.MINOR.PATCH, with optional -prerelease and +build metadata.`);
  process.exit(1);
}

const packageText = fs.readFileSync(packagePath, 'utf8');
try {
  JSON.parse(packageText);
} catch (error) {
  console.error(`package.json contains invalid JSON: ${error.message}`);
  process.exit(1);
}

const versionPattern = /("version"\s*:\s*")[^"]*(")/;
if (!versionPattern.test(packageText)) {
  console.error('package.json does not contain a valid top-level version field.');
  process.exit(1);
}

fs.writeFileSync(packagePath, packageText.replace(versionPattern, `$1${newVersion}$2`), 'utf8');
NODE
then
    exit 1
fi

read -r -p "Enter the commit message: " commit_message
commit_message="${commit_message##+([[:space:]])}"
commit_message="${commit_message%%+([[:space:]])}"
if [[ -z "$commit_message" ]]; then
    fail "A commit message is required."
fi

invoke_git add --all
invoke_git commit -m "$commit_message"

if ! branch="$(git branch --show-current)"; then
    fail "Cannot determine the current branch. Push cancelled."
fi
if [[ -z "$branch" ]]; then
    fail "Cannot determine the current branch. Push cancelled."
fi

invoke_git push origin "$branch"

read -r -p "Enter the tag name or suffix (must contain a number): " tag_input
tag_input="${tag_input##+([[:space:]])}"
tag_input="${tag_input%%+([[:space:]])}"
if [[ -z "$tag_input" ]]; then
    fail "A tag name is required."
fi
if [[ "$tag_input" =~ [[:space:]] ]]; then
    fail "Tag names cannot contain whitespace."
fi
if [[ ! "$tag_input" =~ [0-9] ]]; then
    fail "The tag name must contain a number."
fi

if [[ "${tag_input:0:1}" == [vV] ]]; then
    tag_name="v${tag_input:1}"
else
    tag_name="v$tag_input"
fi

if ! git check-ref-format "refs/tags/$tag_name"; then
    fail "Invalid Git tag name '$tag_name'."
fi

if git rev-parse --verify --quiet "refs/tags/$tag_name" >/dev/null; then
    fail "Tag '$tag_name' already exists."
fi

invoke_git tag "$tag_name" HEAD
invoke_git push origin "refs/tags/$tag_name"

printf 'Updated package.json to %s.\n' "$new_version"
printf "Committed and pushed branch '%s'.\n" "$branch"
printf "Created and pushed tag '%s' at the last commit.\n" "$tag_name"
