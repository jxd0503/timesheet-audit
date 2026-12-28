// Blackbox tests for CSV and JSON rule parsing.

///|
test "csv handles quotes, commas and CRLF" {
  let text = "a,b,c\r\n\"x,1\",\"say \"\"hi\"\"\",plain\r\n\r\nlast,,\r\n"
  let rows = @parse.parse_csv(text)
  assert_eq(rows.length(), 3)
  assert_eq(rows[0].fields, ["a", "b", "c"])
  assert_eq(rows[1].fields[0], "x,1")
  assert_eq(rows[1].fields[1], "say \"hi\"")
  assert_eq(rows[2].fields[0], "last")
  assert_eq(rows[2].fields[1], "")
}

///|
test "csv escapes fields on output" {
  assert_eq(@parse.csv_escape("plain"), "plain")
  assert_eq(@parse.csv_escape("a,b"), "\"a,b\"")
  assert_eq(@parse.csv_escape("a\"b"), "\"a\"\"b\"")
  assert_eq(@parse.csv_line(["a,b", "c"]), "\"a,b\",c")
}

///|
test "parse punches rejects unknown type with line number" {
  let text = "employee_id,name,timestamp,type,device\nE1,A,2026-12-28 08:30,magic,dev\n"
  let ok = try {
    @parse.parse_punches(text) |> ignore
    false
  } catch {
    @parse.ParseError(msg) => msg.contains("line 2")
  }
  assert_true(ok)
}

///|
test "parse punches reads Chinese and English punch types" {
  let text = "employee_id,name,timestamp,type,device\nE1,张三,2026-12-28 08:30,上班,gate\nE1,张三,2026-12-28 17:30,OUT,gate\n"
  let punches = @parse.parse_punches(text)
  assert_eq(punches.length(), 2)
  assert_eq(punches[0].kind, @model.In)
  assert_eq(punches[1].kind, @model.Out)
  assert_eq(punches[1].minute, 1050)
}

///|
test "minimal rules.json gets documented defaults" {
  let text = "{\"shifts\":[{\"id\":\"day\",\"start\":\"09:00\",\"end\":\"18:00\",\"break_minutes\":60}],\"holidays\":[\"2026-12-25\"]}"
  let rules = @parse.parse_rules(text)
  assert_eq(rules.name, "rules")
  assert_eq(rules.default_shift, "day")
  assert_eq(rules.rounding_min, 1)
  assert_eq(rules.grace_late_min, 0)
  assert_eq(rules.night_start_min, 1320)
  assert_eq(rules.night_end_min, 360)
  assert_eq(rules.workweek, [1, 2, 3, 4, 5])
  assert_eq(rules.holidays, ["2026-12-25"])
  assert_eq(rules.shifts[0].end_min, 1080)
}

///|
test "night shift end before start crosses midnight" {
  let text = "{\"shifts\":[{\"id\":\"night\",\"start\":\"22:00\",\"end\":\"06:00\",\"break_minutes\":60}]}"
  let rules = @parse.parse_rules(text)
  assert_eq(rules.shifts[0].start_min, 1320)
  assert_eq(rules.shifts[0].end_min, 1800)
}

///|
test "rules rejects unknown default shift" {
  let text = "{\"shifts\":[{\"id\":\"day\"}],\"default_shift\":\"night\"}"
  let ok = try {
    @parse.parse_rules(text) |> ignore
    false
  } catch {
    @parse.ParseError(msg) => msg.contains("default_shift")
  }
  assert_true(ok)
}

///|
test "adjustments parse voucher types" {
  let text = "employee_id,date,type,minutes,note\nE1,2026-12-28,patch_out,1050,forgot\nE1,2026-12-27,ot_approved,240,inventory\n"
  let items = @parse.parse_adjustments(text)
  assert_eq(items.length(), 2)
  assert_eq(items[0].kind, @model.PatchOut)
  assert_eq(items[0].minutes, 1050)
  assert_eq(items[1].kind, @model.OtApproved)
}
