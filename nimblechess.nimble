# Package

version       = "1.2.0"
author        = "Lihui Zhang"
description   = "A nimble python-chess"
license       = "GPL-3.0-or-later"
srcDir        = "src"


# Dependencies

requires "nim >= 2.4.0"
requires "results >= 0.5.1"
requires "regex >= 0.27.0"

const documentationDir = "htmldocs/"

task docs, "generate HTML documentation":
  --project
  --index:on
  --outdir:htmldocs
  setCommand "doc", "src/nimblechess.nim"

task serve_docs, "serve HTML documentation":
  exec "nimhttpd " & documentationDir
