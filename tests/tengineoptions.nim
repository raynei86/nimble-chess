import std/[options, sequtils, strutils, unittest]
import nimblechess/engine

suite "Engine options":
  test "option map equality":
    var a = initUciOptionMap[string]()
    var b = initUciOptionMap[string]()
    var c = initUciOptionMap[string]()
    check a == b

    a["fOO"] = "bAr"
    b["foo"] = "bAr"
    c["fOo"] = "bar"
    check a == b
    check b == a
    check a != c
    check c != a
    check b != c

    b["hello"] = "world"
    check a != b
    check b != a

  test "option map length and deletion":
    var map = initUciOptionMap[string]()
    check map.len == 0
    map["key"] = "value"
    check map.len == 1
    map.delete("KEY")
    check map.len == 0

  test "option map preserves key casing":
    var map = initUciOptionMap[int]()
    map["Hash"] = 16
    map["threads"] = 4
    check toSeq(map.keys) == @["Hash", "threads"]
    check toSeq(map.values) == @[16, 4]
    check toSeq(map.pairs) == @[("Hash", 16), ("threads", 4)]

  test "check options":
    let option = initEngineOption("UCI_Chess960", "check",
      configValue(false))
    check option.parse(configValue(true)) == configValue(true)
    check option.parse(configValue(false)) == configValue(false)
    check option.parse(configValue()) == configValue(false)
    check option.parse(configValue("true")) == configValue(true)
    check option.parse(configValue("false")) == configValue(false)
    check option.parse(configValue("")) == configValue(false)

  test "spin options":
    let option = initEngineOption("Hash", "spin", configValue(16),
      some(1), some(33554432))
    check option.parse(configValue(32)) == configValue(32)
    check option.parse(configValue("32")) == configValue(32)
    check option.parse(configValue(true)) == configValue(1)

    expect EngineError:
      discard option.parse(configValue(0))
    expect EngineError:
      discard option.parse(configValue(33554433))
    expect EngineError:
      discard option.parse(configValue("not a number"))
    expect EngineError:
      discard option.parse(configValue())

  test "combo options":
    let option = initEngineOption("UCI_Variant", "combo",
      configValue("chess"), values = @["bughouse", "chess", "mini"])
    check option.parse(configValue("chess")) == configValue("chess")
    expect EngineError:
      discard option.parse(configValue("atomic"))

  test "button and string options":
    let button = initEngineOption("Clear Hash", "button", configValue())
    check button.parse(configValue()) == configValue()

    let stringOption = initEngineOption("Debug Log File", "string",
      configValue(""))
    check stringOption.parse(configValue("file.log")) ==
      configValue("file.log")
    expect EngineError:
      discard stringOption.parse(configValue("file\n.log"))

    let unknown = initEngineOption("Mystery", "mystery", configValue())
    expect EngineError:
      discard unknown.parse(configValue(1))

  test "managed options":
    check initEngineOption("UCI_Chess960", "check",
      configValue(false)).isManaged
    check initEngineOption("uci_variant", "combo",
      configValue("chess")).isManaged
    check initEngineOption("MultiPV", "spin", configValue(1)).isManaged
    check initEngineOption("Ponder", "check", configValue(false)).isManaged
    check not initEngineOption("Hash", "spin", configValue(16)).isManaged

  test "configuration chaining":
    var a = initConfigMapping()
    a["Threads"] = configValue(4)
    a["Hash"] = configValue(16)
    let merged = chainConfig(a, initConfigMapping())
    check merged == @[("Threads", configValue(4)), ("Hash", configValue(16))]
