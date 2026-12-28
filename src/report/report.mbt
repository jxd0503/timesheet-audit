// Report writers: CSV ledgers and the human-readable audit trail (Markdown).
// Every string has \n line endings so output is byte-identical on Windows,
// macOS and Linux.

///|
pub const DAILY_HEADER : String = "date,employee_id,name,day_kind,shift_id,scheduled_minutes,late_minutes,early_minutes,normal_minutes,workday_ot_minutes,restday_ot_minutes,holiday_ot_minutes,night_minutes,missing_punch,overtime_unapproved_minutes"

///|
pub const EXCEPTION_HEADER : String = "date,employee_id,code,rule_id,minutes,message"

///|
pub const SUMMARY_HEADER : String = "employee_id,name,days_recorded,scheduled_minutes,normal_minutes,late_minutes,early_minutes,workday_ot_minutes,restday_ot_minutes,holiday_ot_minutes,night_minutes,missing_punch_days,exception_count"

///|
fn join_lines(lines : Array[String]) -> String {
  "\{lines.join("\n")}\n"
}

///|
fn unapproved_minutes(d : @model.DailyResult) -> Int32 {
  let mut total = 0
  for e in d.exceptions {
    if e.code == "UNAPPROVED_OVERTIME" {
      total = total + e.minutes
    }
  }
  total
}

///|
/// Daily ledger as CSV.
pub fn daily_csv(daily : Array[@model.DailyResult]) -> String {
  let lines : Array[String] = [DAILY_HEADER]
  for d in daily {
    lines.push(
      @parse.csv_line([
        d.date,
        d.employee_id,
        d.name,
        d.day_kind.label(),
        d.shift_id,
        d.scheduled_minutes.to_string(),
        d.late_minutes.to_string(),
        d.early_minutes.to_string(),
        d.normal_minutes.to_string(),
        d.workday_ot_minutes.to_string(),
        d.restday_ot_minutes.to_string(),
        d.holiday_ot_minutes.to_string(),
        d.night_minutes.to_string(),
        if d.missing_punch {
          "true"
        } else {
          "false"
        },
        unapproved_minutes(d).to_string(),
      ]),
    )
  }
  join_lines(lines)
}

///|
/// Exception ledger as CSV.
pub fn exceptions_csv(exceptions : Array[@model.ExceptionItem]) -> String {
  let lines : Array[String] = [EXCEPTION_HEADER]
  for e in exceptions {
    lines.push(
      @parse.csv_line([
        e.date,
        e.employee_id,
        e.code,
        e.rule_id,
        e.minutes.to_string(),
        e.message,
      ]),
    )
  }
  join_lines(lines)
}

///|
/// Monthly summary as CSV.
pub fn summary_csv(summaries : Array[@model.MonthlySummary]) -> String {
  let lines : Array[String] = [SUMMARY_HEADER]
  for s in summaries {
    lines.push(
      @parse.csv_line([
        s.employee_id,
        s.name,
        s.days_recorded.to_string(),
        s.scheduled_minutes.to_string(),
        s.normal_minutes.to_string(),
        s.late_minutes.to_string(),
        s.early_minutes.to_string(),
        s.workday_ot_minutes.to_string(),
        s.restday_ot_minutes.to_string(),
        s.holiday_ot_minutes.to_string(),
        s.night_minutes.to_string(),
        s.missing_punch_days.to_string(),
        s.exception_count.to_string(),
      ]),
    )
  }
  join_lines(lines)
}

///|
/// Human-readable audit trail: one section per employee per day with the
/// applied rules and calculation formulas, followed by the exception list.
pub fn audit_markdown(
  rules : @model.RuleSet,
  result : @compute.AuditResult,
) -> String {
  let lines : Array[String] = []
  lines.push("# Timesheet audit trail")
  lines.push("")
  lines.push("- rule set: \{rules.name}")
  lines.push("- daily rows: \{result.daily.length()}")
  lines.push("- exceptions: \{result.exceptions.length()}")
  lines.push(
    "- grace (late / early): \{rules.grace_late_min}m / \{rules.grace_early_min}m",
  )
  lines.push("- overtime rounding unit: \{rules.rounding_min}m")
  lines.push(
    "- night window: \{@timeutil.format_clock(rules.night_start_min)}-\{@timeutil.format_clock(rules.night_end_min)}",
  )
  lines.push(
    "- min rest: \{rules.min_rest_min}m; max continuous: \{rules.max_continuous_min}m",
  )
  lines.push("")
  lines.push("## Daily calculations")
  lines.push("")
  for d in result.daily {
    lines.push(
      "### \{d.date} · \{d.employee_id}\{if d.name != "" { " (" + d.name + ")" } else { "" }} · \{d.day_kind.label()} · shift \{d.shift_id}",
    )
    lines.push("")
    lines.push(
      "- scheduled=\{d.scheduled_minutes}m normal=\{d.normal_minutes}m late=\{d.late_minutes}m early=\{d.early_minutes}m workday_ot=\{d.workday_ot_minutes}m restday_ot=\{d.restday_ot_minutes}m holiday_ot=\{d.holiday_ot_minutes}m night=\{d.night_minutes}m",
    )
    for t in d.traces {
      lines.push("- `\{t.rule_id}` \{t.formula}")
    }
    lines.push("")
  }
  lines.push("## Exceptions")
  lines.push("")
  if result.exceptions.length() == 0 {
    lines.push("None.")
  } else {
    lines.push("| date | employee | code | rule | minutes | message |")
    lines.push("|---|---|---|---|---|---|")
    for e in result.exceptions {
      lines.push(
        "| \{e.date} | \{e.employee_id} | \{e.code} | \{e.rule_id} | \{e.minutes} | \{e.message} |",
      )
    }
  }
  lines.push("")
  join_lines(lines)
}

///|
/// Escape a string for use as a JSON string literal.
pub fn json_escape(s : String) -> String {
  s
  .replace_all(old="\\", new="\\\\")
  .replace_all(old="\"", new="\\\"")
  .replace_all(old="\n", new="\\n")
  .replace_all(old="\r", new="\\r")
  .replace_all(old="\t", new="\\t")
}

///|
fn json_str(s : String) -> String {
  "\"" + json_escape(s) + "\""
}

///|
fn json_bool(b : Bool) -> String {
  if b {
    "true"
  } else {
    "false"
  }
}

///|
fn exception_json(e : @model.ExceptionItem) -> String {
  "{\"date\":" +
  json_str(e.date) +
  ",\"employee_id\":" +
  json_str(e.employee_id) +
  ",\"code\":" +
  json_str(e.code) +
  ",\"rule_id\":" +
  json_str(e.rule_id) +
  ",\"minutes\":" +
  e.minutes.to_string() +
  ",\"message\":" +
  json_str(e.message) +
  "}"
}

///|
fn trace_json(t : @model.RuleTrace) -> String {
  "{\"rule_id\":" +
  json_str(t.rule_id) +
  ",\"formula\":" +
  json_str(t.formula) +
  "}"
}

///|
fn daily_json(d : @model.DailyResult) -> String {
  let exs : Array[String] = []
  for e in d.exceptions {
    exs.push(exception_json(e))
  }
  let trs : Array[String] = []
  for t in d.traces {
    trs.push(trace_json(t))
  }
  "{\"date\":" +
  json_str(d.date) +
  ",\"employee_id\":" +
  json_str(d.employee_id) +
  ",\"name\":" +
  json_str(d.name) +
  ",\"day_kind\":" +
  json_str(d.day_kind.label()) +
  ",\"shift_id\":" +
  json_str(d.shift_id) +
  ",\"scheduled_minutes\":" +
  d.scheduled_minutes.to_string() +
  ",\"late_minutes\":" +
  d.late_minutes.to_string() +
  ",\"early_minutes\":" +
  d.early_minutes.to_string() +
  ",\"normal_minutes\":" +
  d.normal_minutes.to_string() +
  ",\"workday_ot_minutes\":" +
  d.workday_ot_minutes.to_string() +
  ",\"restday_ot_minutes\":" +
  d.restday_ot_minutes.to_string() +
  ",\"holiday_ot_minutes\":" +
  d.holiday_ot_minutes.to_string() +
  ",\"night_minutes\":" +
  d.night_minutes.to_string() +
  ",\"missing_punch\":" +
  json_bool(d.missing_punch) +
  ",\"overtime_unapproved_minutes\":" +
  unapproved_minutes(d).to_string() +
  ",\"exceptions\":[" +
  exs.join(",") +
  "],\"traces\":[" +
  trs.join(",") +
  "]}"
}

///|
fn summary_json(s : @model.MonthlySummary) -> String {
  "{\"employee_id\":" +
  json_str(s.employee_id) +
  ",\"name\":" +
  json_str(s.name) +
  ",\"days_recorded\":" +
  s.days_recorded.to_string() +
  ",\"scheduled_minutes\":" +
  s.scheduled_minutes.to_string() +
  ",\"normal_minutes\":" +
  s.normal_minutes.to_string() +
  ",\"late_minutes\":" +
  s.late_minutes.to_string() +
  ",\"early_minutes\":" +
  s.early_minutes.to_string() +
  ",\"workday_ot_minutes\":" +
  s.workday_ot_minutes.to_string() +
  ",\"restday_ot_minutes\":" +
  s.restday_ot_minutes.to_string() +
  ",\"holiday_ot_minutes\":" +
  s.holiday_ot_minutes.to_string() +
  ",\"night_minutes\":" +
  s.night_minutes.to_string() +
  ",\"missing_punch_days\":" +
  s.missing_punch_days.to_string() +
  ",\"exception_count\":" +
  s.exception_count.to_string() +
  "}"
}

///|
/// Complete audit result as a single JSON document, for downstream systems.
pub fn result_json(
  rules : @model.RuleSet,
  result : @compute.AuditResult,
) -> String {
  let daily : Array[String] = []
  for d in result.daily {
    daily.push(daily_json(d))
  }
  let exceptions : Array[String] = []
  for e in result.exceptions {
    exceptions.push(exception_json(e))
  }
  let summaries : Array[String] = []
  for s in result.summaries {
    summaries.push(summary_json(s))
  }
  let lines : Array[String] = [
    "{",
    "  \"tool\": \"timesheet-audit\",",
    "  \"rule_set\": " + json_str(rules.name) + ",",
    "  \"daily\": [",
    "    " + daily.join(",\n    "),
    "  ],",
    "  \"exceptions\": [",
    "    " + exceptions.join(",\n    "),
    "  ],",
    "  \"summaries\": [",
    "    " + summaries.join(",\n    "),
    "  ]",
    "}",
  ]
  join_lines(lines)
}
