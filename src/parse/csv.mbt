// Input parsing: RFC 4180-style CSV and the `rules.json` rule file.
// Every parse failure carries the 1-based source line so that an operator can
// locate the offending row in the attendance machine export.

///|
#derive(Eq, Debug)
pub suberror ParseError {
  ParseError(String)
}

///|
#derive(Eq, Debug)
pub struct CsvRow {
  /// 1-based line number where the row starts.
  line : Int32
  fields : Array[String]
}

///|
/// Quote a field for CSV output when needed.
pub fn csv_escape(value : String) -> String {
  let needs_quote = value.contains(",") ||
    value.contains("\"") ||
    value.contains("\n") ||
    value.contains("\r")
  if needs_quote {
    "\"" + value.replace(old="\"", new="\"\"") + "\""
  } else {
    value
  }
}

///|
/// Serialize one CSV line (without trailing newline).
pub fn csv_line(fields : Array[String]) -> String {
  fields.map(fn(f) { csv_escape(f) }).join(",")
}

///|
/// Parse CSV text into rows. Supports quoted fields, escaped quotes (`""`),
/// CRLF and LF line endings, and a UTF-8 BOM. Fully blank lines are skipped.
pub fn parse_csv(text : String) -> Array[CsvRow] raise ParseError {
  let rows : Array[CsvRow] = []
  let mut fields : Array[String] = []
  let mut field = ""
  let mut in_quotes = false
  let mut quote_pending = false
  let mut line = 1
  let mut row_line = 1
  let mut field_started = false
  let mut first_char = true
  for c in text {
    if first_char {
      first_char = false
      // Strip UTF-8 BOM (U+FEFF) when present.
      if c.to_int() == 0xFEFF {
        continue
      }
    }
    if in_quotes {
      if c == '"' {
        in_quotes = false
        quote_pending = true
      } else {
        if c == '\n' {
          line = line + 1
        }
        field = field + "\{c}"
      }
    } else if quote_pending {
      if c == '"' {
        field = field + "\""
        in_quotes = true
        quote_pending = false
      } else if c == ',' {
        quote_pending = false
        fields.push(field)
        field = ""
        field_started = false
      } else if c == '\r' {
        // ignore CR, wait for LF
      } else if c == '\n' {
        quote_pending = false
        fields.push(field)
        field = ""
        let is_blank = fields.length() == 1 && fields[0] == ""
        if !is_blank {
          rows.push({ line: row_line, fields, })
        }
        fields = []
        field_started = false
        line = line + 1
        row_line = line
      } else {
        raise ParseError(
          "unexpected character '\{c}' after closing quote on line \{line}",
        )
      }
    } else if c == '"' && !field_started {
      in_quotes = true
      field_started = true
    } else if c == ',' {
      fields.push(field)
      field = ""
      field_started = false
    } else if c == '\r' {
      // ignore CR, wait for LF
    } else if c == '\n' {
      fields.push(field)
      field = ""
      let is_blank = fields.length() == 1 && fields[0] == ""
      if !is_blank {
        rows.push({ line: row_line, fields, })
      }
      fields = []
      field_started = false
      line = line + 1
      row_line = line
    } else {
      field = field + "\{c}"
      field_started = true
    }
  }
  // Final field / row when the file does not end with a newline.
  if in_quotes {
    raise ParseError("unterminated quoted field starting near line \{row_line}")
  }
  if quote_pending || field != "" || fields.length() > 0 || field_started {
    fields.push(field)
    let is_blank = fields.length() == 1 && fields[0] == ""
    if !is_blank {
      rows.push({ line: row_line, fields, })
    }
  }
  rows
}

///|
/// Normalize a header name: trim and lowercase.
pub fn normalize_header(name : String) -> String {
  name.trim().to_lower().to_owned()
}

///|
fn find_column(
  header : Array[String],
  names : Array[String],
  required : String,
) -> Int32 raise ParseError {
  for i = 0; i < header.length(); i = i + 1 {
    for name in names {
      if header[i] == name {
        return i
      }
    }
  }
  raise ParseError("missing required column: \{required}")
}

///|
fn find_optional_column(
  header : Array[String],
  names : Array[String],
) -> Int32? {
  for i = 0; i < header.length(); i = i + 1 {
    for name in names {
      if header[i] == name {
        return Some(i)
      }
    }
  }
  None
}

///|
fn parse_punch_kind(
  text : String,
  line : Int32,
) -> @model.PunchKind raise ParseError {
  match text.trim().to_lower().to_owned() {
    "in" | "上班" | "签到" | "1" | "i" => @model.In
    "out" | "下班" | "签退" | "2" | "o" => @model.Out
    "" => @model.Unknown
    other => raise ParseError("line \{line}: unknown punch type '\{other}'")
  }
}

///|
/// Parse `punches.csv`.
/// Columns: employee_id, name, timestamp, type, [device]
pub fn parse_punches(text : String) -> Array[@model.Punch] raise ParseError {
  let rows = parse_csv(text)
  if rows.length() == 0 {
    return []
  }
  let header = rows[0].fields.map(normalize_header)
  let id_col = find_column(
    header,
    ["employee_id", "员工编号", "工号"],
    "employee_id",
  )
  let name_col = find_column(header, ["name", "姓名"], "name")
  let ts_col = find_column(
    header,
    ["timestamp", "time", "打卡时间"],
    "timestamp",
  )
  let type_col = find_column(header, ["type", "direction", "类型"], "type")
  let device_col = match find_optional_column(header, ["device", "设备"]) {
    Some(i) => i
    None => -1
  }
  let punches : Array[@model.Punch] = []
  for r = 1; r < rows.length(); r = r + 1 {
    let row = rows[r]
    if row.fields.length() != header.length() {
      raise ParseError(
        "line \{row.line}: expected \{header.length()} columns, got \{row.fields.length()}",
      )
    }
    let (date, minute, abs_minute) = @timeutil.parse_timestamp(
      row.fields[ts_col],
    ) catch {
      @timeutil.TimeError(msg) =>
        raise ParseError("line \{row.line}: bad timestamp: \{msg}")
    }
    let kind = parse_punch_kind(row.fields[type_col], row.line)
    let employee_id = row.fields[id_col].trim().to_owned()
    if employee_id == "" {
      raise ParseError("line \{row.line}: empty employee_id")
    }
    punches.push({
      employee_id,
      name: row.fields[name_col].trim().to_owned(),
      date,
      minute,
      abs_minute,
      kind,
      device: if device_col >= 0 {
        row.fields[device_col].trim().to_owned()
      } else {
        ""
      },
      line: row.line,
    })
  }
  punches
}

///|
/// Parse `adjustments.csv`.
/// Columns: employee_id, date, type, minutes, note
/// type: patch_in | patch_out | leave | ot_approved
pub fn parse_adjustments(
  text : String,
) -> Array[@model.Adjustment] raise ParseError {
  let rows = parse_csv(text)
  if rows.length() == 0 {
    return []
  }
  let header = rows[0].fields.map(normalize_header)
  let id_col = find_column(
    header,
    ["employee_id", "员工编号", "工号"],
    "employee_id",
  )
  let date_col = find_column(header, ["date", "日期", "班次日"], "date")
  let type_col = find_column(header, ["type", "类型"], "type")
  let minutes_col = find_column(header, ["minutes", "分钟"], "minutes")
  let note_col = find_column(header, ["note", "备注"], "note")
  let items : Array[@model.Adjustment] = []
  for r = 1; r < rows.length(); r = r + 1 {
    let row = rows[r]
    if row.fields.length() != header.length() {
      raise ParseError(
        "line \{row.line}: expected \{header.length()} columns, got \{row.fields.length()}",
      )
    }
    let day_index = @timeutil.parse_date(row.fields[date_col]) catch {
      @timeutil.TimeError(msg) =>
        raise ParseError("line \{row.line}: bad date: \{msg}")
    }
    let kind = match row.fields[type_col].trim().to_lower().to_owned() {
      "patch_in" | "补卡上班" => @model.PatchIn
      "patch_out" | "补卡下班" => @model.PatchOut
      "leave" | "请假" => @model.Leave
      "ot_approved" | "加班审批" => @model.OtApproved
      other =>
        raise ParseError("line \{row.line}: unknown adjustment type '\{other}'")
    }
    let minutes = @string.parse_int(row.fields[minutes_col].trim()) catch {
      _ => raise ParseError("line \{row.line}: minutes must be an integer")
    }
    if minutes < 0 {
      raise ParseError("line \{row.line}: minutes must not be negative")
    }
    let employee_id = row.fields[id_col].trim().to_owned()
    if employee_id == "" {
      raise ParseError("line \{row.line}: empty employee_id")
    }
    items.push({
      employee_id,
      date: @timeutil.format_date(day_index),
      kind,
      minutes,
      note: row.fields[note_col].trim().to_owned(),
      line: row.line,
    })
  }
  items
}
