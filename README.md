<p align="center"><img src="assets/icon.png" width="160" alt="Icono"></p>

# FNF Simple Project: Legacy

Juego de ritmo estilo FNF hecho con [LÖVE 11.5](https://love2d.org/), con editores, mods y scripts Lua/Python.
El manual está en [LEEME.md](LEEME.md).

## Jugar desde el código

```
love .
```

## Compilar en GitHub

Cada `push` a `main` compila solo. Los archivos salen en la pestaña **Actions**, dentro de la ejecución, en **Artifacts**:

| Artifact | Contenido |
|---|---|
| `windows` | Carpeta con el `.exe` (con icono) y sus DLL |
| `linux` | AppImage x86_64 |
| `love` | Archivo `.love` |

Para publicar una versión en **Releases**:

```
git tag v1.0.0
git push origin v1.0.0
```

## Compilar en tu PC

Necesitas Python 3.

- Windows (PowerShell 7): `pwsh tools/build_windows.ps1`
- Linux: `bash tools/build_linux.sh`

El resultado queda en `dist/`.

## Mods en la versión compilada

- Windows: `%APPDATA%\fnf-simple-legacy\mods`
- Linux: `~/.local/share/fnf-simple-legacy/mods`

## Licencias

Las fuentes usan la SIL Open Font License (`assets/fonts/licenses/`). LÖVE usa la licencia zlib.
