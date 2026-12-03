## Engine options and configuration values.

import std/[options, strutils, tables]
import ./errors
export options, tables

type
  ConfigKind* {.pure.} = enum
    ## The kind of an engine configuration value.
    cvNone
    cvString
    cvInt
    cvBool

  ConfigValue* = object
    ## A value passed to an engine option.
    case kind*: ConfigKind
    of cvNone:
      discard
    of cvString:
      str*: string
    of cvInt:
      num*: int
    of cvBool:
      boolVal*: bool

  ConfigMapping* = OrderedTable[string, ConfigValue]
    ## Engine options keyed by name.

  EngineOption* = object
    ## Information about an available engine option.
    name*: string
    optionType*: string
      ## The UCI option type, such as `check`, `spin` or `combo`.
    default*: ConfigValue
    min*, max*: Option[int]
      ## Bounds for a `spin` option.
    values*: seq[string]
      ## Allowed values for a `combo` option.

  UciOptionMap*[T] = object
    ## A map with case-insensitive keys that preserves the original casing.
    store: OrderedTable[string, tuple[key: string, value: T]]

const managedOptions = ["uci_chess960", "uci_variant", "multipv", "ponder"]

func configValue*(): ConfigValue =
  ## Creates an empty configuration value.
  ConfigValue(kind: cvNone)

func configValue*(value: string): ConfigValue =
  ConfigValue(kind: cvString, str: value)

func configValue*(value: int): ConfigValue =
  ConfigValue(kind: cvInt, num: value)

func configValue*(value: bool): ConfigValue =
  ConfigValue(kind: cvBool, boolVal: value)

func `==`*(a, b: ConfigValue): bool =
  if a.kind != b.kind:
    return false
  case a.kind
  of cvNone: true
  of cvString: a.str == b.str
  of cvInt: a.num == b.num
  of cvBool: a.boolVal == b.boolVal

func `$`*(value: ConfigValue): string =
  case value.kind
  of cvNone: "none"
  of cvString: value.str
  of cvInt: $value.num
  of cvBool:
    if value.boolVal: "true" else: "false"

func asString(value: ConfigValue): string =
  $value

func truthy(value: ConfigValue): bool =
  case value.kind
  of cvNone: false
  of cvString: value.str.len > 0 and value.str != "false"
  of cvInt: value.num != 0
  of cvBool: value.boolVal

proc toInt(option: EngineOption, value: ConfigValue): int =
  case value.kind
  of cvInt:
    value.num
  of cvBool:
    if value.boolVal: 1 else: 0
  of cvString:
    try:
      parseInt(value.str)
    except ValueError:
      raise newException(EngineError,
        "expected integer for spin option '" & option.name &
        "', got: " & $value)
  of cvNone:
    raise newException(EngineError,
      "expected integer for spin option '" & option.name & "', got: none")

func initEngineOption*(name, optionType: string, default: ConfigValue,
                       min = none(int), max = none(int),
                       values: seq[string] = @[]): EngineOption =
  ## Creates information about an engine option.
  EngineOption(name: name, optionType: optionType, default: default,
               min: min, max: max, values: values)

proc parse*(option: EngineOption, value: ConfigValue): ConfigValue =
  ## Validates and normalizes a value for an engine option.
  case option.optionType.toLowerAscii
  of "check":
    configValue(truthy(value))
  of "spin":
    let number = option.toInt(value)
    if option.min.isSome and number < option.min.get:
      raise newException(EngineError,
        "expected value for option '" & option.name & "' to be at least " &
        $option.min.get & ", got: " & $number)
    if option.max.isSome and option.max.get < number:
      raise newException(EngineError,
        "expected value for option '" & option.name & "' to be at most " &
        $option.max.get & ", got: " & $number)
    configValue(number)
  of "combo":
    let text = value.asString
    if text notin option.values:
      raise newException(EngineError,
        "invalid value for combo option '" & option.name & "', got: " &
        text & " (available: " &
        (if option.values.len > 0: option.values.join(", ") else: "-") & ")")
    configValue(text)
  of "button", "reset", "save":
    configValue()
  of "string", "file", "path":
    let text = value.asString
    if '\n' in text or '\r' in text:
      raise newException(EngineError,
        "invalid line-break in string option '" & option.name & "': " &
        $value)
    configValue(text)
  else:
    raise newException(EngineError,
      "unknown option type: '" & option.optionType & "'")

func isManaged*(option: EngineOption): bool =
  ## Tests if the option is managed automatically.
  option.name.toLowerAscii in managedOptions

func initConfigMapping*(): ConfigMapping =
  ## Creates an empty engine configuration.
  initOrderedTable[string, ConfigValue]()

func chainConfig*(a, b: ConfigMapping): seq[(string, ConfigValue)] =
  ## Merges two configurations, with `a` taking precedence over `b`.
  ##
  ## If both `Hash` and `Threads` are present, `Hash` is moved after
  ## `Threads`, as recommended by Stockfish.
  var merged = initConfigMapping()
  for key, value in a:
    merged[key] = value
  for key, value in b:
    if not merged.contains(key):
      merged[key] = value

  if merged.contains("Hash") and merged.contains("Threads"):
    let hashValue = merged["Hash"]
    merged.del("Hash")
    merged["Hash"] = hashValue

  for key, value in merged:
    result.add((key, value))

func initUciOptionMap*[T](): UciOptionMap[T] =
  ## Creates an empty option map.
  UciOptionMap[T](store: initOrderedTable[
    string, tuple[key: string, value: T]]())

proc `[]=`*[T](map: var UciOptionMap[T], key: string, value: T) =
  ## Sets an option, preserving the casing of `key`.
  map.store[key.toLowerAscii] = (key: key, value: value)

func `[]`*[T](map: UciOptionMap[T], key: string): T =
  ## Gets an option by case-insensitive key.
  map.store[key.toLowerAscii].value

func contains*[T](map: UciOptionMap[T], key: string): bool =
  ## Tests if an option exists.
  map.store.contains(key.toLowerAscii)

func len*[T](map: UciOptionMap[T]): int =
  ## Counts the options.
  map.store.len

proc delete*[T](map: var UciOptionMap[T], key: string) =
  ## Removes an option.
  map.store.del(key.toLowerAscii)

iterator pairs*[T](map: UciOptionMap[T]): (string, T) =
  ## Iterates over options in insertion order.
  for _, entry in map.store:
    yield (entry.key, entry.value)

iterator keys*[T](map: UciOptionMap[T]): string =
  ## Iterates over the original key casing in insertion order.
  for _, entry in map.store:
    yield entry.key

iterator values*[T](map: UciOptionMap[T]): T =
  ## Iterates over option values in insertion order.
  for _, entry in map.store:
    yield entry.value

func copy*[T](map: UciOptionMap[T]): UciOptionMap[T] =
  ## Copies an option map.
  UciOptionMap[T](store: map.store)

func `==`*[T](a, b: UciOptionMap[T]): bool =
  if a.len != b.len:
    return false
  for key, value in a.pairs:
    if not b.contains(key) or b[key] != value:
      return false
  true

func `$`*[T](map: UciOptionMap[T]): string =
  var parts: seq[string]
  for key, value in map.pairs:
    parts.add(key & ": " & $value)
  "UciOptionMap({" & parts.join(", ") & "})"
