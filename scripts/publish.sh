#!/bin/bash
# Run from a clean, current main checkout. Re-run with the same version to resume.
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-}
[[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || {
  echo "Usage: scripts/publish.sh X.Y.Z" >&2
  exit 1
}
tag=v$version
branch=release/cask-$tag
repo=Rubyherp/FreeDock
cask=Casks/freedock.rb
asset=FreeDock-$version.dmg
export GH_REPO=$repo
fail() { echo "$*" >&2; exit 1; }

[[ "$(git branch --show-current)" == main && -z "$(git status --porcelain)" ]] ||
  fail "Start on a clean main branch."
case "$(git remote get-url --push origin)" in
  https://github.com/Rubyherp/FreeDock.git|git@github.com:Rubyherp/FreeDock.git) ;;
  *) fail "Expected Rubyherp/FreeDock as origin." ;;
esac
gh auth status --hostname github.com >/dev/null
git fetch origin main --tags
base=$(git rev-parse HEAD)
[[ "$base" == "$(git rev-parse origin/main)" ]] || fail "Fast-forward main before publishing."
current=$(awk -F'"' '/^  version "/ {print $2}' "$cask")
ruby -e 'exit(Gem::Version.new(ARGV[0]) > Gem::Version.new(ARGV[1]))' "$version" "$current" ||
  fail "Version must be newer than $current."

if ! git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null; then
  git push origin "$base:refs/tags/$tag"
else
  git merge-base --is-ancestor "refs/tags/$tag" "$base" || fail "Tag is outside main."
fi

if [[ "$(gh release view "$tag" --json isDraft -q .isDraft 2>/dev/null || true)" != false ]]; then
  for _ in {1..30}; do
    run=$(gh run list --workflow release.yml --branch "$tag" --event push --limit 1 --json databaseId -q '.[0].databaseId // empty')
    [[ -n "$run" ]] && break
    sleep 5
  done
  [[ -n "$run" ]] || fail "Release workflow did not start for $tag."
  gh run watch "$run" --exit-status --interval 15
fi
[[ "$(gh release view "$tag" --json isDraft,isPrerelease -q '.isDraft or .isPrerelease')" == false ]] ||
  fail "Expected a published stable release."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
gh release download "$tag" -p "$asset" -p SHA256SUMS.txt -D "$tmp"
gh attestation verify "$tmp/$asset" --repo "$repo" --source-ref "refs/tags/$tag" \
  --signer-workflow "$repo/.github/workflows/release.yml"
sha=$(shasum -a 256 "$tmp/$asset" | cut -d' ' -f1)
grep -Fxq "$sha  $asset" "$tmp/SHA256SUMS.txt" || fail "DMG checksum mismatch."

# Use a temporary index so the maintainer's checkout stays on main.
sed -E -e "s/^  version \"[^\"]+\"$/  version \"$version\"/" \
  -e "s/^  sha256 \"[0-9a-f]{64}\"$/  sha256 \"$sha\"/" "$cask" > "$tmp/cask.rb"
grep -Fxq "  version \"$version\"" "$tmp/cask.rb"
grep -Fxq "  sha256 \"$sha\"" "$tmp/cask.rb"
ruby -c "$tmp/cask.rb"
tree=$(
  export GIT_INDEX_FILE="$tmp/index"
  git read-tree "$base"
  git update-index --cacheinfo 100644,"$(git hash-object -w "$tmp/cask.rb")","$cask"
  git write-tree
)
if git ls-remote --exit-code --heads origin "$branch" >/dev/null; then
  git fetch origin "$branch"
  head=$(git rev-parse FETCH_HEAD)
  [[ "$(git rev-parse "$head^{tree}")" == "$tree" ]] || fail "Unexpected existing branch contents."
else
  head=$(git commit-tree "$tree" -p "$base" -m "chore: update FreeDock cask to $version")
  git push origin "$head:refs/heads/$branch"
fi
pr=$(gh pr list --base main --head "$branch" --json number -q '.[0].number // empty')
if [[ -z "$pr" ]]; then
  pr=$(gh pr create --base main --head "$branch" --title "Update FreeDock cask to $version" \
    --body "Verified the release workflow attestation and SHA-256 for $asset ($sha).")
fi
echo "Cask PR: $pr"
for _ in {1..60}; do
  checks=$(gh pr checks "$pr" --json name,bucket -q '.[] | [.name, .bucket] | @tsv' || true)
  if grep -Eq '^(Test[[:space:]]|Lint[[:space:]]fail)' <<<"$checks"; then break; fi
  sleep 10
done
grep -q '^Test[[:space:]]' <<<"$checks" || fail "Test did not start. Inspect PR $pr."
gh pr checks "$pr" --watch --interval 15
git fetch origin main
[[ "$(git show "origin/main:$cask")" == "$(cat "$cask")" ]] || fail "Cask changed while waiting for CI."
gh pr merge "$pr" --squash --match-head-commit "$head"
git pull --ff-only origin main
cmp "$tmp/cask.rb" "$cask"
