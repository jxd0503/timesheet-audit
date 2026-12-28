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
