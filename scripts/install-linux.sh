#!/usr/bin/env bash
# Installs E-Boekhouden Ledenexport for the current user on Linux (CachyOS/Arch, Debian,
# Ubuntu, Fedora, ...), with a menu item and icon, so the app starts from the app launcher
# or with `eboekhouden-ledenexport`.
#
#   scripts/install-linux.sh                 build (needs the .NET SDK 11) and install
#   scripts/install-linux.sh <file>          install a ready-made program file, e.g. a
#                                            downloaded EBoekhoudenLedenexport-v<version>-linux-x64
#   scripts/install-linux.sh --uninstall     remove the installation again
#
#   --scale=<factor>    let the app scale itself, e.g. --scale=1.5 with fractional scaling
#                       under Hyprland with force_zero_scaling (see README)
#
# No root needed: everything goes into ~/.local. Running it again updates the installation.

set -euo pipefail

cd "$(dirname "$0")/.."

ID=eboekhouden-ledenexport           # program name, name of the .desktop file and the icon
WM_CLASS=EBoekhoudenLedenexport      # window class of the app (= AssemblyName), for task bars
PROJECT=src/EBoekhouden.Ledenexport
ASSETS=$PROJECT/Assets

DATA=${XDG_DATA_HOME:-$HOME/.local/share}
BIN_DIR=$HOME/.local/bin
PROGRAM=$BIN_DIR/$ID
DESKTOP=$DATA/applications/$ID.desktop
ICON_SVG=$DATA/icons/hicolor/scalable/apps/$ID.svg
ICON_PNG=$DATA/icons/hicolor/256x256/apps/$ID.png

MENU_NAME="E-Boekhouden Ledenexport"
MENU_COMMENT="Leden- of donateurlijst uit e-Boekhouden exporteren als PDF, CSV of ODS"
KEYWORDS="e-boekhouden;eboekhouden;leden;ledenlijst;ledenadministratie;donateurs;vereniging;export;pdf;csv;ods;members;"

fail() { echo "Error: $*" >&2; exit 1; }
step() { echo "==> $*"; }

refresh_caches() {
    command -v update-desktop-database >/dev/null && update-desktop-database -q "$DATA/applications" || true
    command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -q -t "$DATA/icons/hicolor" 2>/dev/null || true
}

source_file=""
uninstall=false
scale=""
for arg in "$@"; do
    case "$arg" in
        --uninstall) uninstall=true ;;
        --scale=*)
            scale=${arg#*=}
            [[ "$scale" =~ ^[0-9]+([.][0-9]+)?$ ]] || fail "the scale must be a number, e.g. 1.5" ;;
        -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) fail "unknown option $arg" ;;
        *) [[ -z "$source_file" ]] || fail "too many arguments"; source_file=$arg ;;
    esac
done

# --- Uninstall --------------------------------------------------------------------

if $uninstall; then
    step "Uninstalling"
    rm -fv "$PROGRAM" "$DESKTOP" "$ICON_SVG" "$ICON_PNG"
    refresh_caches
    echo "Done."
    exit 0
fi

# --- Find or build the program ----------------------------------------------------

if [[ -n "$source_file" ]]; then
    [[ -f "$source_file" ]] || fail "file '$source_file' not found"
    # A Linux program starts with the ELF signature; catches e.g. installing the .exe by mistake.
    [[ "$(head -c 4 "$source_file" | od -An -c | tr -d ' ')" == '177ELF' ]] \
        || fail "'$source_file' is not a Linux program; download the ...-linux-x64 file"
else
    case "$(uname -m)" in
        x86_64) rid=linux-x64 ;;
        aarch64|arm64) rid=linux-arm64 ;;
        *) fail "processor $(uname -m) is not supported" ;;
    esac
    command -v dotnet >/dev/null || fail "dotnet (SDK 11) is not installed; install it, or give a downloaded program file"
    step "Building for $rid"
    dotnet publish "$PROJECT" -c Release -r "$rid" \
        --self-contained true -p:PublishSingleFile=true \
        -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true \
        -p:DebugType=none -o "publish/$rid" -v quiet -nologo
    source_file=publish/$rid/EBoekhoudenLedenexport
fi

# --- Install ----------------------------------------------------------------------

step "Installing in ~/.local"
install -Dm755 "$source_file" "$PROGRAM"
install -Dm644 "$ASSETS/icon.svg" "$ICON_SVG"
install -Dm644 "$ASSETS/icon.png" "$ICON_PNG"
mkdir -p "$(dirname "$DESKTOP")"
cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=$MENU_NAME
Comment=$MENU_COMMENT
Exec=${scale:+env AVALONIA_GLOBAL_SCALE_FACTOR=$scale }"$PROGRAM"
Icon=$ID
Terminal=false
Categories=Office;Finance;
Keywords=$KEYWORDS
StartupWMClass=$WM_CLASS
EOF
refresh_caches

echo "  program:    $PROGRAM"
echo "  menu item:  $DESKTOP"
echo "  icon:       $ICON_SVG"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) echo "Note: $BIN_DIR is not in your PATH; starting from the launcher still works." ;;
esac
echo "Done. Start the app from your app launcher (\"$MENU_NAME\") or with: $ID"
