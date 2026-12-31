#!/bin/bash
# Puts a release made by tools/release.sh on GitHub. Needs `gh`, signed in. See docs/UPDATES.md.
#   tools/publish.sh --draft 0.1.1    uploads everything as a draft: only you see it, no game fetches it
#   tools/publish.sh 0.1.1            the same and makes it public (or publishes the draft that is there). Every game fetches it at its next start
source "$(dirname "$0")/_env.sh"
stop() { echo "STOP: $*"; exit 1; }
draft=; [ "$1" = --draft ] && { draft=1; shift; }
v="$1"; [ $# = 1 ] || { sed -n '2,4p' "$0"; exit 2; }
dir=.builds/release/v$v; notes=.builds/release/v$v.md
[ -s "$dir/version.json" ] && [ -s "$notes" ] || stop "$dir is not there. Make it first: tools/release.sh $v (or --full $v)"
repo=$(python3 -c 'import json; print(json.load(open("data/updates.json"))["github"])')
gh auth status >/dev/null 2>&1 || stop "gh is not signed in: gh auth login"
[ -z "$(git status --porcelain -- .)" ] || stop "there are changes that are not committed. Commit and push them, so that the tag shows what was released"
commit=$(git rev-parse HEAD)
gh api "repos/$repo/commits/$commit" --silent 2>/dev/null || stop "the last commit is not on GitHub yet: git push"
[ -s "$dir.commit" ] && [ "$(cat "$dir.commit")" != "$commit" ] && ! git diff --quiet "$(cat "$dir.commit")" HEAD -- . ':!docs' ':!tests' ':!tools' ':!README.md' \
	&& stop "the game changed since $dir was made. Delete that folder and run tools/release.sh again"

state=$(gh release view "v$v" --repo "$repo" --json isDraft --jq .isDraft 2>/dev/null)
[ "$state" = false ] && stop "v$v is public already. Never replace it, make the next version"
[ "$state" = true ] || gh release create "v$v" --repo "$repo" --draft --target "$commit" --title "Dead Silly $v" --notes-file "$notes" >/dev/null || stop "GitHub did not take the release"
gh release upload "v$v" --repo "$repo" --clobber "$dir"/* || stop "the upload broke off. Run this again, it carries on"

# Everything up, and byte for byte what we made? GitHub keeps a SHA-256 of every file.
there=$(gh release view "v$v" --repo "$repo" --json assets --jq '.assets[] | "\(.digest | ltrimstr("sha256:"))  \(.name)"' | sort)
here=$(cd "$dir" && sha256sum -- * | sort)
[ "$there" = "$here" ] || { diff <(echo "$here") <(echo "$there"); stop "the files on GitHub are not the ones in $dir. Nothing was made public"; }
[ -n "$draft" ] && { echo "Draft v$v is up and checked, nobody else sees it. Make it public: tools/publish.sh $v"; exit; }

gh release edit "v$v" --repo "$repo" --target "$commit" --draft=false --latest >/dev/null || stop "could not make it public"
for i in {1..48}; do # what the game itself asks for GitHub can take minutes
	curl -fsSL "https://github.com/$repo/releases/latest/download/version.json" 2>/dev/null | cmp -s - "$dir/version.json" && { echo "v$v is public, games fetch it from now on: https://github.com/$repo/releases/tag/v$v"; exit; }
	sleep 5
done
stop "v$v is public, but version.json does not come back as we made it. Look at https://github.com/$repo/releases"
