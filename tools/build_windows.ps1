# Crea dist/FNF-Simple-Project-Legacy-windows.zip (exe con icono).
# Uso (en Windows, desde la raiz del repo):  pwsh tools/build_windows.ps1
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$love = "11.5"
$name = "FNF Simple Project Legacy"

New-Item -ItemType Directory -Force build, dist | Out-Null
python tools/build_love.py build/game.love
if ($LASTEXITCODE -ne 0) { throw "No se pudo crear el .love" }

Invoke-WebRequest "https://github.com/love2d/love/releases/download/$love/love-$love-win64.zip" -OutFile build/love.zip
Invoke-WebRequest "https://github.com/electron/rcedit/releases/download/v2.0.0/rcedit-x64.exe" -OutFile build/rcedit.exe
Expand-Archive build/love.zip build -Force
$src = "build/love-$love-win64"
$out = "build/$name"
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory $out | Out-Null

# El icono se pone ANTES de pegar el juego: rcedit estropearia el .exe ya unido.
$exe = "build/base.exe"
Copy-Item "$src/love.exe" $exe -Force
& ./build/rcedit.exe $exe --set-icon packaging/icon.ico `
  --set-version-string FileDescription $name `
  --set-version-string ProductName $name `
  --set-version-string OriginalFilename "$name.exe"
if ($LASTEXITCODE -ne 0) { throw "rcedit fallo" }

$final = [IO.File]::Create((Join-Path (Resolve-Path $out) "$name.exe"))
foreach ($part in $exe, "build/game.love") {
  $in = [IO.File]::OpenRead((Resolve-Path $part))
  $in.CopyTo($final)
  $in.Close()
}
$final.Close()

Copy-Item "$src/*.dll" $out
Copy-Item "$src/license.txt" "$out/LOVE-license.txt"
Copy-Item LEEME.md $out
Compress-Archive -Path $out -DestinationPath dist/FNF-Simple-Project-Legacy-windows.zip -Force
Write-Host "Creado dist/FNF-Simple-Project-Legacy-windows.zip"
