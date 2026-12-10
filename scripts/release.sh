#!/usr/bin/env bash
# Creates a new release of E-Boekhouden Ledenexport and publishes it on GitHub, with a
# self-contained program file for Windows and for Linux (no .NET needed to run them).
#
#   scripts/release.sh <version> [release-notes.md] [--dry-run] [-y]
#
#   <version>           e.g. 1.4.0 (without "v"); the tag becomes v<version>
#   release-notes.md    optional: the text for the release. Without a file the script drafts
#                       notes from the commit messages since the previous release and opens
#                       them in $VISUAL / $EDITOR to finish them.
#   --dry-run           only build and package (in publish/release/), publish nothing
#   -y                  do not ask for confirmation and do not open an editor
#
# A "Downloads" section (file names, how to start them, checksums) is always added at the
# end of the notes. Steps: check (clean working tree, on main, tag does not exist yet, gh
# logged in), write the release notes, set the version in the project and commit it, build
# for Windows and Linux, package, push main and create the release with the files.

set -euo pipefail

cd "$(dirname "$0")/.."

PROJECT=src/EBoekhouden.Ledenexport
CSPROJ=$PROJECT/EBoekhouden.Ledenexport.csproj
NAME=EBoekhoudenLedenexport          # AssemblyName: name of the program and the release files
TITLE="E-Boekhouden Ledenexport"
PLATFORMS=(win-x64 linux-x64)        # add linux-arm64 here for an ARM build as well

fail() { echo "Error: $*" >&2; exit 1; }
step() { echo; echo "==> $*"; }

version=""
notes_source=""
dry_run=false
yes=false
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=true ;;
        -y) yes=true ;;
        -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) fail "unknown option $arg" ;;
        *)
            if [[ -z "$version" ]]; then version=$arg
            elif [[ -z "$notes_source" ]]; then notes_source=$arg
            else fail "too many arguments"
            fi ;;
    esac
done

[[ -n "$version" ]] || fail "give a version, e.g. scripts/release.sh 1.4.0"
version=${version#v}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "the version must look like 1.2.3, not '$version'"
tag=v$version
[[ -z "$notes_source" || -f "$notes_source" ]] || fail "release notes '$notes_source' not found"

# --- Checks -----------------------------------------------------------------------

step "Checking"
command -v dotnet >/dev/null || fail "dotnet (SDK 11) is not installed"
dotnet --list-sdks | grep -q '^1[1-9]\.' || fail "the .NET SDK 11 (or newer) is needed to build; found: $(dotnet --list-sdks | cut -d' ' -f1 | tr '\n' ' ')"
[[ -z "$(git status --porcelain)" ]] || fail "the working tree has uncommitted changes; commit or stash them first"
if ! $dry_run; then
    command -v gh >/dev/null || fail "GitHub CLI (gh) is not installed"
    gh auth status >/dev/null 2>&1 || fail "not logged in to GitHub; run 'gh auth login'"
    [[ "$(git branch --show-current)" == main ]] || fail "releases are made from main"
    git fetch --quiet --tags origin
    [[ -z "$(git rev-list HEAD..origin/main)" ]] || fail "origin/main has commits that are not here yet; run 'git pull' first"
    ! git rev-parse -q --verify "refs/tags/$tag" >/dev/null || fail "tag $tag already exists"
    ! gh release view "$tag" >/dev/null 2>&1 || fail "release $tag already exists on GitHub"
fi
previous_tag=$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true)
echo "Version $version, tag $tag${previous_tag:+ (previous: $previous_tag)}$($dry_run && echo ' (dry run: nothing will be published)')"

# --- Release notes ----------------------------------------------------------------
# Before anything is built or committed, so stopping here leaves nothing behind.

rm -rf publish
out=publish/release
mkdir -p "$out"
notes=$out/release-notes.md

step "Release notes"
if [[ -n "$notes_source" ]]; then
    cp "$notes_source" "$notes"
    echo "From $notes_source"
else
    {
        echo "<!-- Concept, opgesteld uit de commits sinds ${previous_tag:-het begin}. Pas aan en sla op;"
        echo "     regels tussen <!-- en --> verdwijnen. De sectie Downloads komt er vanzelf onder. -->"
        echo
        echo "## Wijzigingen"
        git log --no-merges --reverse --format='- %s' ${previous_tag:+"$previous_tag"..HEAD} \
            | grep -v -E '^- (Set version to|Merge )' || echo "- (geen commits gevonden)"
    } > "$notes"
    editor=${VISUAL:-${EDITOR:-}}
    if ! $yes && ! $dry_run && [[ -n "$editor" && -t 0 ]]; then
        $editor "$notes"
    else
        echo "Draft written to $notes$([[ -z "$editor" ]] && ! $yes && echo ' (set $EDITOR to edit it here, or pass a notes file)')"
    fi
    # Drop the instruction comment (also when it spans several lines).
    sed -i '/<!--/,/-->/d' "$notes"
fi
[[ -n "$(tr -d '[:space:]' < "$notes")" ]] || fail "the release notes are empty; nothing was released"

{
    echo
    echo "## Downloads"
    echo "Losse programmabestanden, self-contained: er hoeft geen .NET geïnstalleerd te zijn."
    echo
    echo "- **Windows x64**: \`$NAME-$tag-win-x64.exe\` — downloaden en starten. Windows kan"
    echo "  waarschuwen dat de uitgever onbekend is: kies *Meer informatie* → *Toch uitvoeren*."
    echo "- **Linux x64** (Debian, Ubuntu, CachyOS/Arch, Fedora en andere glibc-distributies):"
    echo "  \`$NAME-$tag-linux-x64\` — \`chmod +x $NAME-$tag-linux-x64\` en starten, of"
    echo "  installeren met menu-item en icoon via \`scripts/install-linux.sh $NAME-$tag-linux-x64\`"
    echo "  vanuit een checkout van de repository."
    echo
    echo "Controleren of een download compleet en ongewijzigd is: zet \`SHA256SUMS\` in dezelfde map"
    echo "en draai \`sha256sum -c SHA256SUMS --ignore-missing\`."
} >> "$notes"

# --- Set the version --------------------------------------------------------------

current=$(sed -n 's|.*<Version>\(.*\)</Version>.*|\1|p' "$CSPROJ")
[[ -n "$current" ]] || fail "no <Version> found in $CSPROJ"
if [[ "$current" != "$version" ]]; then
    if $dry_run; then
        echo "Project version is $current; a real release changes it to $version (dry run: built as $version, not committed)"
    else
        step "Version $current → $version"
        sed -i.bak "s|<Version>$current</Version>|<Version>$version</Version>|" "$CSPROJ" && rm -f "$CSPROJ.bak"
        git commit --quiet -m "Set version to $version" -- "$CSPROJ"
        git log --oneline -1
    fi
else
    echo "Project version is already $version"
fi

# --- Build ------------------------------------------------------------------------

for rid in "${PLATFORMS[@]}"; do
    step "Building for $rid"
    dotnet publish "$PROJECT" -c Release -r "$rid" \
        --self-contained true -p:PublishSingleFile=true \
        -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true \
        -p:DebugType=none -p:Version="$version" -o "publish/$rid" -v quiet -nologo

    # Only the program file is released, so nothing else may be needed next to it. Debug
    # symbols of native libraries (Windows) are not needed to run it.
    find "publish/$rid" -maxdepth 1 -name '*.pdb' -delete
    extra=$(find "publish/$rid" -mindepth 1 -not -name "$NAME" -not -name "$NAME.exe")
    [[ -z "$extra" ]] || fail "the $rid build has files next to the program that would be missing from the release:"$'\n'"$extra"
done

# --- Package ----------------------------------------------------------------------

step "Packaging"
files=()
for rid in "${PLATFORMS[@]}"; do
    case "$rid" in
        win-*)
            target=$out/$NAME-$tag-$rid.exe
            cp "publish/$rid/$NAME.exe" "$target" ;;
        *)
            target=$out/$NAME-$tag-$rid
            cp "publish/$rid/$NAME" "$target"
            chmod +x "$target" ;;
    esac
    files+=("$target")
done

# Checksums, so a download can be checked: sha256sum -c SHA256SUMS --ignore-missing
sums=$out/SHA256SUMS
(
    cd "$out"
    names=("${files[@]##*/}")
    if command -v sha256sum >/dev/null; then sha256sum "${names[@]}"; else shasum -a 256 "${names[@]}"; fi
) > "$sums"
files+=("$sums")
ls -lh "${files[@]}"

step "Release notes for $tag"
cat "$notes"

if $dry_run; then
    step "Dry run done; the files and the release notes are in $out/"
    exit 0
fi

# --- Publish ----------------------------------------------------------------------

if ! $yes; then
    echo
    read -r -p "Push main and publish release $tag on GitHub? [y/N] " answer
    [[ "$answer" =~ ^[yYjJ]$ ]] || { echo "Stopped; nothing was published (the version commit is still there locally)."; exit 1; }
fi

step "Pushing main"
git push --quiet origin main

step "Creating release $tag"
gh release create "$tag" "${files[@]}" \
    --target main \
    --title "$tag - $TITLE" \
    --notes-file "$notes"

git fetch --quiet --tags origin
step "Done: $(gh release view "$tag" --json url -q .url)"
