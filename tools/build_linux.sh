#!/usr/bin/env bash
# Crea dist/FNF-Simple-Project-Legacy-x86_64.AppImage
# Uso (en Linux, desde la raiz del repo):  bash tools/build_linux.sh
set -euo pipefail
cd "$(dirname "$0")/.."
LOVE=11.5
ID=fnf-simple-legacy

mkdir -p build dist
python3 tools/build_love.py build/game.love

cd build
[ -f love.AppImage ] || curl -fsSL -o love.AppImage \
  "https://github.com/love2d/love/releases/download/$LOVE/love-$LOVE-x86_64.AppImage"
[ -f appimagetool ] || curl -fsSL -o appimagetool \
  "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
chmod +x love.AppImage appimagetool

rm -rf squashfs-root AppDir
./love.AppImage --appimage-extract >/dev/null
mv squashfs-root AppDir

cp game.love AppDir/game.love
sed -i 's|^#FUSE_PATH="\$APPDIR/my_game.love"|FUSE_PATH="$APPDIR/game.love"|' AppDir/AppRun
grep -q '^FUSE_PATH="\$APPDIR/game.love"' AppDir/AppRun || { echo "No se pudo editar AppRun"; exit 1; }

rm -f AppDir/love.svg AppDir/love.desktop AppDir/.DirIcon
cp ../assets/icon.png "AppDir/$ID.png"
ln -s "$ID.png" AppDir/.DirIcon
cat > "AppDir/$ID.desktop" <<DESKTOP
[Desktop Entry]
Name=FNF Simple Project: Legacy
Exec=love
Icon=$ID
Type=Application
Categories=Game;
Terminal=false
DESKTOP

ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 ./appimagetool AppDir ../dist/FNF-Simple-Project-Legacy-x86_64.AppImage
echo "Creado dist/FNF-Simple-Project-Legacy-x86_64.AppImage"
