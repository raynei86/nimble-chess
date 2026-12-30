## Internal helpers for parsing untrusted text.

import std/parseutils

func parseWholeInt*(text: string, value: var int): bool =
  ## Parses a text that consists entirely of an integer.
  ##
  ## Returns false and leaves `value` unchanged if the text is malformed or
  ## the integer is out of range, where `parseInt` would raise.
  var parsed = 0
  try:
    result = parseInt(text, parsed) == text.len
  except ValueError:
    result = false
  if result:
    value = parsed
