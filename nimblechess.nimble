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

# Tests of the modules that have been rewritten for Nimony so far.
const nimonyTests = ["tpiece", "tbitboard", "tmove", "toutcome", "tbaseboard",
  "tboard", "tmovegen", "tgameend", "tfen", "tnotation", "tepd",
  "tpacked", "tzobrist", "tnimblechess"]

task test, "run the tests of the modules rewritten for Nimony":
  for name in nimonyTests:
    exec "nimony c -r --nimcache:nimcache --outdir:build tests/" & name & ".nim"

const documentationDir = "htmldocs/"

task docs, "generate HTML documentation":
  --project
  --index:on
  --outdir:htmldocs
  setCommand "doc", "src/nimblechess.nim"

task serve_docs, "serve HTML documentation":
  exec "nimhttpd " & documentationDir
