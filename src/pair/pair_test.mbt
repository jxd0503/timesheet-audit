// Blackbox tests for punch pairing.

///|
fn mk_punch(
  employee_id : String,
  date : String,
  clock : String,
  kind : @model.PunchKind,
  line : Int32,
) -> @model.Punch {
  let (d, minute, abs_minute) = @timeutil.parse_timestamp(date + " " + clock) catch {
    _ => abort("bad fixture timestamp")
  }
  {
    employee_id,
    name: "Test",
    date: d,
    minute,
    abs_minute,
    kind,
    device: "dev-1",
    line,
  }
}

///|
test "normal in-out pair" {
  let punches = [
    mk_punch("E001", "2026-12-28", "08:30", @model.In, 2),
    mk_punch("E001", "2026-12-28", "17:30", @model.Out, 3),
  ]
  let result = @pair.pair_punches(punches)
  assert_eq(result.segments.length(), 1)
  assert_eq(result.exceptions.length(), 0)
  assert_eq(@pair.total_segment_minutes(result.segments), 540)
}

///|
test "input order does not matter" {
  let a = [
    mk_punch("E001", "2026-12-28", "17:30", @model.Out, 3),
    mk_punch("E001", "2026-12-28", "08:30", @model.In, 2),
  ]
  let b = [
    mk_punch("E001", "2026-12-28", "08:30", @model.In, 2),
    mk_punch("E002", "2026-12-28", "09:00", @model.In, 4),
    mk_punch("E002", "2026-12-28", "18:00", @model.Out, 5),
    mk_punch("E001", "2026-12-28", "17:30", @model.Out, 3),
  ]
  let ra = @pair.pair_punches(a)
  let rb = @pair.pair_punches(b)
  assert_eq(ra.segments.length(), 1)
  assert_eq(rb.segments.length(), 2)
  assert_eq(rb.segments[0].employee_id, "E001")
  assert_eq(rb.segments[1].employee_id, "E002")
}

///|
test "cross midnight segment" {
  let punches = [
    mk_punch("E001", "2026-12-28", "22:00", @model.In, 2),
    mk_punch("E001", "2026-12-29", "06:00", @model.Out, 3),
  ]
  let result = @pair.pair_punches(punches)
  assert_eq(result.segments.length(), 1)
  assert_eq(@pair.total_segment_minutes(result.segments), 480)
}

///|
test "missing out punch is reported" {
  let punches = [mk_punch("E001", "2026-12-28", "08:30", @model.In, 2)]
  let result = @pair.pair_punches(punches)
  assert_eq(result.segments.length(), 0)
  assert_eq(result.exceptions.length(), 1)
  assert_eq(result.exceptions[0].code, "MISSING_OUT")
  assert_eq(result.exceptions[0].rule_id, "ATT-01")
}

///|
test "orphan out punch is reported" {
  let punches = [mk_punch("E001", "2026-12-28", "17:30", @model.Out, 2)]
  let result = @pair.pair_punches(punches)
  assert_eq(result.segments.length(), 0)
  assert_eq(result.exceptions[0].code, "ORPHAN_OUT")
}

///|
test "duplicate in punch keeps the earlier one" {
  let punches = [
    mk_punch("E001", "2026-12-28", "08:30", @model.In, 2),
    mk_punch("E001", "2026-12-28", "08:30", @model.In, 3),
    mk_punch("E001", "2026-12-28", "17:30", @model.Out, 4),
  ]
  let result = @pair.pair_punches(punches)
  assert_eq(result.segments.length(), 1)
  assert_eq(@pair.total_segment_minutes(result.segments), 540)
  assert_eq(result.exceptions.length(), 1)
  assert_eq(result.exceptions[0].code, "DUPLICATE_PUNCH")
}

///|
test "missing out is reported per employee at boundary" {
  let punches = [
    mk_punch("E001", "2026-12-28", "08:30", @model.In, 2),
    mk_punch("E002", "2026-12-28", "09:00", @model.In, 3),
    mk_punch("E002", "2026-12-28", "18:00", @model.Out, 4),
  ]
  let result = @pair.pair_punches(punches)
  assert_eq(result.segments.length(), 1)
  assert_eq(result.exceptions.length(), 1)
  assert_eq(result.exceptions[0].employee_id, "E001")
}
