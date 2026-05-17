# AGENTS.md — git_extension

## Project summary

Godot 4.6 GDExtension (C++) wrapping **libgit2** to expose Git operations to GDScript. Registers a single `MyGitClass` (RefCounted). The demo project under `demo/` is a modified Godot "Save/Load" demo that uses the extension to version-control save files — it also serves as the test harness via GUT.

## Architecture

```
src/register_types.*   — GDExtension entry point (git_extension_init)
src/my_git_class.h     — MyGitClass declaration
src/my_git_class.cpp   — _bind_methods + get_git_error
src/my_git_class_repo.cpp       — init_repository, get_repo_state
src/my_git_class_index.cpp      — add, restore
src/my_git_class_commit.cpp     — commit, add_and_commit
src/my_git_class_branch.cpp     — switch_branch, merge
src/my_git_class_config.cpp     — set_config
godot-cpp/             — submodule: C++ bindings (master/v10.x)
thirdparty/libgit2/    — submodule: libgit2 C library
demo/                  — Godot 4.6 project (test app + GUT tests)
```

## First-time setup

```
git submodule update --init --recursive
```

### GUT test framework

The `demo/addons/` directory is **gitignored** — only the `.gdextension` file is tracked. Install GUT into the demo project through the Godot AssetLib or manually. The `.gdextension` and `.gutconfig.json` are already in place once GUT is present.

## Build

### 1. Build libgit2 (static library, one-time)

From WSL, cross-compile for Windows using the provided CMake toolchain:

```bash
cmake -B thirdparty/libgit2/build-windows -S thirdparty/libgit2 \
  -DCMAKE_TOOLCHAIN_FILE=mingw-w64-x86_64.cmake \
  -DBUILD_SHARED_LIBS=OFF -DBUILD_CLI=OFF
cmake --build thirdparty/libgit2/build-windows
```

The SConstruct hardcodes the path `thirdparty/libgit2/build-windows` for headers and static lib (`git2`).

### 2. Build the GDExtension

```bash
scons platform=windows target=template_debug
# or: target=template_release
```

SCons produces `demo/addons/git_extension/bin/libgit_extension.dll` (MinGW cross-compile prefix is `lib`).

**Important naming mismatch:** The `.gdextension` file expects **different filenames per target**:
- `libgit_extension_debug.dll`
- `libgit_extension_release.dll`

SCons outputs the same basename regardless of target. Rename manually after build to match the `.gdextension` entries.

For other platforms, consult the library paths in `demo/addons/git_extension/git_extension.gdextension` and rename accordingly (the `.gdextension` file is the authoritative source for runtime library resolution).

## Run tests

Tests use **GUT** and live in `demo/test/unit/`. Run from the console:

```bash
/mnt/c/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path demo \
  -s addons/gut/gut_cmdln.gd
```

The Godot path must match what's configured in `.vscode/settings.json` (`gut-extension.godotOverridePath`). Adjust if your Godot install differs.

GUT config lives at `demo/.gutconfig.json` (the root-level `.gutconfig.json_` is a stale copy — ignore it).

## Key conventions and gotchas

- **GDScript indentation**: tabs, not spaces (`.vscode/settings.json:23`)
- **Line endings**: LF only (`.vscode/settings.json:17`)
- **Godot version**: targets 4.6 (`compatibility_minimum = "4.6"` in `.gdextension`, `config/features=PackedStringArray("4.6")` in `project.godot`)
- **Every method calls `git_libgit2_init()`/`git_libgit2_shutdown()` independently** — these are not ref-counted globally; each method manages its own lifecycle
- **`MyGitClass`** methods return `String` ("success" or an error message), not Godot Error codes
- **`add(…, p_update=true)`** calls `git_index_update_all` (like `git add --update`), ignoring the `p_file_path` parameter entirely
- **`.gitignore`** excludes `demo/addons` entirely, including GUT. Files in subdirectories can still be tracked if committed before the ignore rule was added — the `.gdextension` and its `.uid` are exceptions
- **Windows cross-compile** is the main dev workflow (WSL → MinGW), as reflected in the SConstruct platform conditions and the CMake toolchain file
- **No CI workflows** exist in this repo
