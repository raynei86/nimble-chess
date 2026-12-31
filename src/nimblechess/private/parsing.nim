## Internal helpers for parsing untrusted text.

import std/options

func parseCount*(text: string): Option[int] =
  ## Reads a whole number that is not negative.
  ##
  ## Returns none if there is anything other than digits, or if the number is
  ## too large.
  var number = 0
  for c in text:
    if c notin {'0'..'9'}:
      return none[int]()
    let digit = ord(c) - ord('0')
    if number > (high(int) - digit) div 10:
      return none[int]()
    number = 10 * number + digit
  if text.len > 0: some(number) else: none[int]()

func parseInteger*(text: string): Option[int] =
  ## Reads a whole number with an optional sign.
  ##
  ## Returns none if there is anything else, or if the number does not fit.
  if text == $low(int):
    # Without its sign, this number is too large.
    return some(low(int))
  if text.len == 0 or text[0] notin {'+', '-'}:
    return parseCount(text)
  let count = parseCount(text[1 ..< text.len])
  if count.isSome and text[0] == '-': some(-count.get) else: count
