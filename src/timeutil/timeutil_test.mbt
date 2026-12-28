// Blackbox tests for the timeutil package.

///|
test "civil date round trips" {
  assert_eq(@timeutil.days_from_civil(1970, 1, 1), 0)
  let d = @timeutil.days_from_civil(2026, 12, 28)
  assert_eq(d, 20815)
  assert_eq(@timeutil.civil_from_days(d), (2026, 12, 28))
  assert_eq(@timeutil.format_date(d), "2026-12-28")
}

///|
test "weekday of known dates" {
  // 2026-12-28 is a Monday.
  let d = @timeutil.days_from_civil(2026, 12, 28)
  assert_eq(@timeutil.weekday_iso(d), 1)
  // 1970-01-01 was a Thursday.
  assert_eq(@timeutil.weekday_iso(0), 4)
  // 2027-01-01 is a Friday.
  assert_eq(@timeutil.weekday_iso(@timeutil.days_from_civil(2027, 1, 1)), 5)
}

///|
test "parse date rejects malformed input" {
  let ok = try {
    @timeutil.parse_date("2026-02-30") |> ignore
    false
  } catch {
    @timeutil.TimeError(_) => true
  }
  assert_true(ok)
}

///|
test "parse clock and timestamp" {
  assert_eq(@timeutil.parse_clock("08:30"), 510)
  assert_eq(@timeutil.parse_clock("22:00"), 1320)
  let d = @timeutil.days_from_civil(2026, 12, 28)
  let (date, minute, abs_minute) = @timeutil.parse_timestamp("2026-12-28 22:00")
  assert_eq(date, "2026-12-28")
  assert_eq(minute, 1320)
  assert_eq(abs_minute, d * 1440 + 1320)
}

///|
test "night overlap across midnight" {
  // 22:00-06:00 window; shift 20:00 -> 23:30 overlaps 90 minutes.
  let start = 20 * 60
  let end = 23 * 60 + 30
  assert_eq(@timeutil.night_overlap(start, end, 22 * 60, 6 * 60), 90)
  // 05:00 -> 07:00 overlaps 60 minutes (05:00-06:00).
  let s2 = 5 * 60
  let e2 = 7 * 60
  assert_eq(@timeutil.night_overlap(s2, e2, 22 * 60, 6 * 60), 60)
  // 12:00 -> 14:00 overlaps none.
  assert_eq(@timeutil.night_overlap(12 * 60, 14 * 60, 22 * 60, 6 * 60), 0)
}

///|
test "format helpers" {
  assert_eq(@timeutil.format_clock(510), "08:30")
  assert_eq(@timeutil.format_duration(510), "8h30m")
  assert_eq(@timeutil.format_duration(0), "0h0m")
  let d = @timeutil.days_from_civil(2026, 12, 28)
  assert_eq(@timeutil.stamp_of(d * 1440 + 1320), ("2026-12-28", "22:00"))
}
