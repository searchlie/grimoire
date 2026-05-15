#!/usr/bin/env python
import os

env = SConscript("godot-cpp/SConstruct")

# libgit2 の静的ライブラリとヘッダを追加
env.Append(CPPPATH=["thirdparty/libgit2/build-windows/include"])
env.Append(LIBPATH=["thirdparty/libgit2/build-windows"])
env.Append(LIBS=["git2"])   # Windows は "git2"

# openssl/zlib などlibgit2の依存ライブラリ（OS依存）
if env["platform"] == "windows":
    env.Append(LIBS=["winhttp", "rpcrt4", "ole32", "crypt32", "ws2_32"])
elif env["platform"] == "linuxbsd":
    env.Append(LIBS=["ssl", "crypto", "z", "pthread"])
elif env["platform"] == "macos":
    env.Append(LIBS=["ssl", "crypto", "z"])

# ソース
sources = Glob("src/*.cpp")

# 出力先（demo プロジェクトの bin/ へ）
libname = "git_extension"
output_path = "demo/addons/git_extension/bin/"

library = env.SharedLibrary(
    output_path + libname,
    source=sources,
)
Default(library)