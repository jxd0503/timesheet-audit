// Calendar and clock helpers. Dates are represented as day indices (days since
// 1970-01-01, proleptic Gregorian calendar); clocks are minutes of day.

///|
#derive(Eq, Debug)
pub suberror TimeError {
  TimeError(String)
}

///|
pub fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// Days since 1970-01-01 for a civil date (Howard Hinnant's algorithm).
pub fn days_from_civil(year : Int32, month : Int32, day : Int32) -> Int32 {
  let y = if month <= 2 { year - 1 } else { year }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = month + (if month > 2 { -3 } else { 9 })
  let doy = (153 * mp + 2) / 5 + day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Inverse of `days_from_civil`: returns (year, month, day).
pub fn civil_from_days(day_index : Int32) -> (Int32, Int32, Int32) {
  let z = day_index + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let mut y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = mp + (if mp < 10 { 3 } else { -9 })
  if m <= 2 {
    y = y + 1
  }
  (y, m, d)
}

///|
/// ISO weekday: 1 = Monday .. 7 = Sunday. 1970-01-01 was a Thursday.
pub fn weekday_iso(day_index : Int32) -> Int32 {
  let w = (day_index + 3) % 7
  if w < 0 {
    w + 8
  } else {
    w + 1
  }
}

///|
fn parse_digits(text : StringView, what : String) -> Int32 raise TimeError {
  if text.length() == 0 {
    raise TimeError("\{what} is empty")
  }
  let mut value = 0
  for c in text {
    let code = c.to_int()
    if code < 48 || code > 57 {
      raise TimeError("\{what} contains a non-digit character: '\{c}'")
    }
    value = value * 10 + (code - 48)
  }
  value
}

///|
/// Parse `YYYY-MM-DD` into a day index.
pub fn parse_date(text : StringView) -> Int32 raise TimeError {
  let s = text.trim()
  let parts = s.split("-").to_array()
  guard parts is [ys, ms, ds] else {
    raise TimeError("invalid date (expected YYYY-MM-DD): \{s}")
  }
  let y = parse_digits(ys, "year")
  let m = parse_digits(ms, "month")
  let d = parse_digits(ds, "day")
  if y < 1970 || y > 2200 || m < 1 || m > 12 || d < 1 || d > days_in_month(y, m) {
    raise TimeError("date out of range: \{s}")
  }
  days_from_civil(y, m, d)
}

///|
/// Format a day index as `YYYY-MM-DD`.
pub fn format_date(day_index : Int32) -> String {
  let (y, m, d) = civil_from_days(day_index)
  let ys = if y < 1000 { "0" + y.to_string() } else { y.to_string() }
  let ms = if m < 10 { "0" + m.to_string() } else { m.to_string() }
  let ds = if d < 10 { "0" + d.to_string() } else { d.to_string() }
  "\{ys}-\{ms}-\{ds}"
}

///|
/// Parse `HH:MM` (24h clock, also accepts `H:MM`) into minutes of day.
pub fn parse_clock(text : StringView) -> Int32 raise TimeError {
  let s = text.trim()
  let parts = s.split(":").to_array()
  guard parts is [hs, ms] else {
    raise TimeError("invalid clock time (expected HH:MM): \{s}")
  }
  let h = parse_digits(hs, "hour")
  let m = parse_digits(ms, "minute")
  if h < 0 || h > 23 || m < 0 || m > 59 {
    raise TimeError("clock time out of range: \{s}")
  }
  h * 60 + m
}

///|
/// Parse `YYYY-MM-DD HH:MM` (or `YYYY-MM-DDTHH:MM`) into
/// `(canonical date, minute of day, absolute minute)`.
pub fn parse_timestamp(
  text : StringView,
) -> (String, Int32, Int32) raise TimeError {
  let s = text.trim().to_owned()
  let normalized = if s.contains("T") { s.replace(old="T", new=" ") } else { s }
  let parts = normalized.split(" ").filter(fn(x) { x.length() > 0 }).to_array()
  guard parts is [date_part, clock_part] else {
    raise TimeError("invalid timestamp (expected YYYY-MM-DD HH:MM): \{s}")
  }
  let day_index = parse_date(date_part)
  let minute = parse_clock(clock_part)
  (format_date(day_index), minute, day_index * 1440 + minute)
}

///|
/// Format minutes of day as `HH:MM`.
pub fn format_clock(minute : Int32) -> String {
  let normalized = (minute % 1440 + 1440) % 1440
  let h = normalized / 60
  let m = normalized % 60
  let hs = if h < 10 { "0" + h.to_string() } else { h.to_string() }
  let ms = if m < 10 { "0" + m.to_string() } else { m.to_string() }
  "\{hs}:\{ms}"
}

///|
/// Format a duration in minutes as `8h30m` (negative values get a leading `-`).
pub fn format_duration(minutes : Int32) -> String {
  let sign = if minutes < 0 { "-" } else { "" }
  let abs_value = if minutes < 0 { -minutes } else { minutes }
  let h = abs_value / 60
  let m = abs_value % 60
  "\{sign}\{h}h\{m}m"
}

///|
/// Add `delta` minutes to an absolute minute and return `(date string, HH:MM)`.
pub fn stamp_of(abs_minute : Int32) -> (String, String) {
  let day_index = abs_minute / 1440
  let minute = abs_minute % 1440
  (format_date(day_index), format_clock(minute))
}

///|
/// Overlap length in minutes between [a_start, a_end) and [b_start, b_end).
pub fn overlap_minutes(
  a_start : Int32,
  a_end : Int32,
  b_start : Int32,
  b_end : Int32,
) -> Int32 {
  let lo = if a_start > b_start { a_start } else { b_start }
  let hi = if a_end < b_end { a_end } else { b_end }
  if hi > lo {
    hi - lo
  } else {
    0
  }
}

///|
/// Overlap of [start, end) with the recurring nightly window
/// [night_start, night_end) that may cross midnight.
pub fn night_overlap(
  start : Int32,
  end : Int32,
  night_start : Int32,
  night_end : Int32,
) -> Int32 {
  if end <= start {
    return 0
  }
  let night_len = if night_end > night_start {
    night_end - night_start
  } else {
    night_end + 1440 - night_start
  }
  if night_len <= 0 {
    return 0
  }
  // Walk each calendar day touched by the interval.
  let first_day = start / 1440
  let last_day = (end - 1) / 1440
  let mut total = 0
  for d = first_day; d <= last_day; d = d + 1 {
    // Night window opening on day d.
    let w_start = d * 1440 + night_start
    let w_end = w_start + night_len
    total = total + overlap_minutes(start, end, w_start, w_end)
    // Night window opening on the previous day may spill into day d.
    let p_start = (d - 1) * 1440 + night_start
    let p_end = p_start + night_len
    total = total + overlap_minutes(start, end, p_start, p_end)
  }
  total
}
