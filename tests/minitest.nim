## A small subset of `unittest`, which Nimony does not provide.
##
## A failed check is reported with its location and sets the exit status of the
## program to 1. The remaining checks still run.

import std/[result, syncio]

{.feature: "assumeSync".}

var failedChecks = 0

proc beginSuite*(name: string) =
  ## Reports the start of a group of tests.
  echo "[Suite] ", name

proc beginTest*() =
  ## Starts counting the failed checks of a test.
  failedChecks = 0

proc endTest*(name: string) =
  ## Reports the result of a test.
  if failedChecks == 0:
    echo "  [OK] ", name
  else:
    echo "  [FAILED] ", name

proc failCheck*(filename: string, line: int, expression: string) =
  ## Records a failed check.
  inc failedChecks
  programResult = 1
  echo "    ", filename, "(", line, "): check failed: ", expression

template suite*(name: string, body: untyped) {.untyped.} =
  ## Groups tests under a name.
  block:
    beginSuite(name)
    body

template test*(name: string, body: untyped) {.untyped.} =
  ## Runs the checks of a test and reports the result.
  block:
    beginTest()
    body
    endTest(name)

template check*(condition: untyped) {.untyped.} =
  ## Checks a condition without stopping the test if it is false.
  if not (condition):
    let location = instantiationInfo()
    failCheck(location.filename, location.line, astToStr(condition))

proc quitWithError*(filename: string, line: int, message: string) {.noreturn.} =
  ## Reports an unexpected error and ends the program.
  quit(filename & "(" & $line & "): unexpected error: " & message)

template valueOf*(parsed: untyped): untyped {.untyped.} =
  ## Gets the value of a `Result`, or ends the program with its error.
  case parsed
  of Ok(value):
    value
  of Err(message):
    quitWithError(instantiationInfo().filename, instantiationInfo().line,
      message)
