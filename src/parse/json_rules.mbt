// `rules.json` loader. All numeric limits have documented defaults so a
// minimal rule file only needs a name, shifts and holiday calendar.

///|
fn get_field(obj : Map[String, @json.Json], key : String) -> @json.Json? {
  obj.get(key)
}

///|
fn json_as_int(value : @json.Json, what : String) -> Int32 raise ParseError {
  match value {
    @json.Json::Number(d, ..) => {
      let i = d.to_int()
      if i.to_double() != d {
        raise ParseError("\{what} must be an integer")
      }
      i
    }
    _ => raise ParseError("\{what} must be a number")
  }
}

///|
fn json_as_string(value : @json.Json, what : String) -> String raise ParseError {
  match value {
    @json.Json::String(s) => s
    _ => raise ParseError("\{what} must be a string")
  }
}

///|
fn json_as_string_array(
  value : @json.Json,
  what : String,
) -> Array[String] raise ParseError {
  match value {
    @json.Json::Array(items) => {
      let out : Array[String] = []
      for item in items {
        out.push(json_as_string(item, what))
      }
      out
    }
    _ => raise ParseError("\{what} must be an array of strings")
  }
}

///|
fn int_field(
  obj : Map[String, @json.Json],
  key : String,
  default : Int32,
) -> Int32 raise ParseError {
  match get_field(obj, key) {
    Some(v) => json_as_int(v, key)
    None => default
  }
}

///|
fn string_field(
  obj : Map[String, @json.Json],
  key : String,
  default : String,
) -> String raise ParseError {
  match get_field(obj, key) {
    Some(v) => json_as_string(v, key)
    None => default
  }
}

///|
fn parse_shift(
  value : @json.Json,
  index : Int32,
) -> @model.ShiftDef raise ParseError {
  let obj = match value {
    @json.Json::Object(m) => m
    _ => raise ParseError("shifts[\{index}] must be an object")
  }
  let id = match get_field(obj, "id") {
    Some(v) => json_as_string(v, "shifts[\{index}].id")
    None => raise ParseError("shifts[\{index}].id is required")
  }
  if id == "" {
    raise ParseError("shifts[\{index}].id must not be empty")
  }
  let name = string_field(obj, "name", id)
  let start_text = string_field(obj, "start", "09:00")
  let end_text = string_field(obj, "end", "18:00")
  let start_min = @timeutil.parse_clock(start_text) catch {
    @timeutil.TimeError(msg) =>
      raise ParseError("shifts[\{index}].start: \{msg}")
  }
  let end_clock = @timeutil.parse_clock(end_text) catch {
    @timeutil.TimeError(msg) => raise ParseError("shifts[\{index}].end: \{msg}")
  }
  // An end clock not later than the start clock means the shift crosses midnight.
  let end_min = if end_clock <= start_min {
    end_clock + 1440
  } else {
    end_clock
  }
  let break_minutes = int_field(obj, "break_minutes", 0)
  let break_threshold_min = int_field(obj, "break_threshold_min", 360)
  if break_minutes < 0 || break_minutes >= end_min - start_min {
    raise ParseError("shifts[\{index}].break_minutes is out of range")
  }
  if break_threshold_min < 0 {
    raise ParseError("shifts[\{index}].break_threshold_min must be >= 0")
  }
  { id, name, start_min, end_min, break_minutes, break_threshold_min, }
}

///|
/// Parse the contents of `rules.json` into a `RuleSet`.
pub fn parse_rules(text : String) -> @model.RuleSet raise ParseError {
  let json = @json.parse(text) catch {
    e => raise ParseError("rules.json is not valid JSON: \{e}")
  }
  let obj = match json {
    @json.Json::Object(m) => m
    _ => raise ParseError("rules.json must be a JSON object")
  }
  let name = string_field(obj, "name", "rules")
  let shift_values = match get_field(obj, "shifts") {
    Some(@json.Json::Array(items)) => items
    Some(_) => raise ParseError("shifts must be an array")
    None => raise ParseError("shifts is required")
  }
  if shift_values.length() == 0 {
    raise ParseError("shifts must contain at least one shift")
  }
  let shifts : Array[@model.ShiftDef] = []
  let seen_shift_ids : Map[String, Bool] = Map([])
  for i = 0; i < shift_values.length(); i = i + 1 {
    let shift = parse_shift(shift_values[i], i)
    if seen_shift_ids.contains(shift.id) {
      raise ParseError("shifts[\{i}].id '\{shift.id}' is duplicated")
    }
    seen_shift_ids.set(shift.id, true)
    shifts.push(shift)
  }
  let default_shift = string_field(obj, "default_shift", shifts[0].id)
  let mut seen_default = false
  for s in shifts {
    if s.id == default_shift {
      seen_default = true
    }
  }
  if !seen_default {
    raise ParseError(
      "default_shift '\{default_shift}' is not defined in shifts",
    )
  }
  let grace_late_min = int_field(obj, "grace_late_min", 0)
  let grace_early_min = int_field(obj, "grace_early_min", 0)
  if grace_late_min < 0 {
    raise ParseError("grace_late_min must be >= 0")
  }
  if grace_early_min < 0 {
    raise ParseError("grace_early_min must be >= 0")
  }
  let rounding_min = int_field(obj, "rounding_min", 1)
  if rounding_min < 1 {
    raise ParseError("rounding_min must be >= 1")
  }
  let night_start_text = string_field(obj, "night_start", "22:00")
  let night_end_text = string_field(obj, "night_end", "06:00")
  let night_start_min = @timeutil.parse_clock(night_start_text) catch {
    @timeutil.TimeError(msg) => raise ParseError("night_start: \{msg}")
  }
  let night_end_min = @timeutil.parse_clock(night_end_text) catch {
    @timeutil.TimeError(msg) => raise ParseError("night_end: \{msg}")
  }
  let min_rest_min = int_field(obj, "min_rest_min", 660)
  let max_continuous_min = int_field(obj, "max_continuous_min", 720)
  if min_rest_min < 0 {
    raise ParseError("min_rest_min must be >= 0")
  }
  if max_continuous_min < 0 {
    raise ParseError("max_continuous_min must be >= 0")
  }
  let workweek = match get_field(obj, "workweek") {
    Some(@json.Json::Array(items)) => {
      if items.length() == 0 {
        raise ParseError("workweek must contain at least one weekday (1..7)")
      }
      let days : Array[Int32] = []
      for item in items {
        let d = json_as_int(item, "workweek[]")
        if d < 1 || d > 7 {
          raise ParseError("workweek values must be 1..7")
        }
        days.push(d)
      }
      days
    }
    Some(_) => raise ParseError("workweek must be an array of numbers")
    None => [1, 2, 3, 4, 5]
  }
  let holidays = match get_field(obj, "holidays") {
    Some(v) =>
      json_as_string_array(v, "holidays") |> normalize_dates("holidays")
    None => []
  }
  let make_up_workdays = match get_field(obj, "make_up_workdays") {
    Some(v) =>
      json_as_string_array(v, "make_up_workdays")
      |> normalize_dates("make_up_workdays")
    None => []
  }
  {
    name,
    shifts,
    default_shift,
    grace_late_min,
    grace_early_min,
    rounding_min,
    night_start_min,
    night_end_min,
    min_rest_min,
    max_continuous_min,
    workweek,
    holidays,
    make_up_workdays,
  }
}

///|
fn normalize_dates(
  dates : Array[String],
  what : String,
) -> Array[String] raise ParseError {
  let out : Array[String] = []
  for d in dates {
    let day_index = @timeutil.parse_date(d) catch {
      @timeutil.TimeError(msg) => raise ParseError("\{what}: \{msg}")
    }
    out.push(@timeutil.format_date(day_index))
  }
  out
}
