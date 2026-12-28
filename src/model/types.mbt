// Domain model for timesheet-audit.
// All times are minute offsets from local midnight. No timezone database is
// required: the tool audits punches exactly as recorded on the clock.

///|
/// Direction of a punch record.
#derive(Eq, Debug)
pub(all) enum PunchKind {
  In
  Out
  Unknown
}

///|
/// One raw punch record from the attendance machine export.
#derive(Eq, Debug)
pub(all) struct Punch {
  employee_id : String
  name : String
  /// Calendar date of the punch, `YYYY-MM-DD`.
  date : String
  /// Minute of day, 0..1439.
  minute : Int32
  /// Absolute minute = date_index * 1440 + minute (date_index is days since 1970-01-01).
  abs_minute : Int32
  kind : PunchKind
  device : String
  /// 1-based source line for error reporting.
  line : Int32
}

///|
/// Kind of a calendar day under the audit rules.
#derive(Eq, Debug)
pub(all) enum DayKind {
  Workday
  Restday
  Holiday
}

///|
/// A shift template. `end_min` may be greater than 1440 for a shift that
/// crosses midnight (e.g. 22:00 -> 06:00 is start=1320, end=1800).
#derive(Eq, Debug)
pub(all) struct ShiftDef {
  id : String
  name : String
  start_min : Int32
  end_min : Int32
  /// Unpaid break minutes deducted from the worked time.
  break_minutes : Int32
  /// Break is deducted only when the gross worked time reaches this threshold.
  break_threshold_min : Int32
}

///|
/// Complete rule set loaded from `rules.json`. Every calculated figure in the
/// output can be traced back to one of these rule identifiers.
#derive(Eq, Debug)
pub(all) struct RuleSet {
  name : String
  shifts : Array[ShiftDef]
  default_shift : String
  grace_late_min : Int32
  grace_early_min : Int32
  /// Overtime is rounded down to this unit (in minutes).
  rounding_min : Int32
  night_start_min : Int32
  night_end_min : Int32
  min_rest_min : Int32
  max_continuous_min : Int32
  /// ISO weekday numbers (1 = Monday .. 7 = Sunday) that are normal workdays.
  workweek : Array[Int32]
  /// `YYYY-MM-DD` dates treated as statutory holidays.
  holidays : Array[String]
  /// `YYYY-MM-DD` weekend days that are adjusted to workdays (调休上班日).
  make_up_workdays : Array[String]
}

///|
/// Type of an adjustment voucher (补卡 / 请假 / 已批准加班).
#derive(Eq, Debug)
pub(all) enum AdjustmentKind {
  PatchIn
  PatchOut
  Leave
  OtApproved
}

///|
/// An adjustment voucher that repairs or annotates raw punch data.
#derive(Eq, Debug)
pub(all) struct Adjustment {
  employee_id : String
  /// The shift date the adjustment applies to, `YYYY-MM-DD`.
  date : String
  kind : AdjustmentKind
  minutes : Int32
  note : String
  line : Int32
}

///|
/// One audit finding. `rule_id` points to a documented rule.
#derive(Eq, Debug)
pub(all) struct ExceptionItem {
  employee_id : String
  date : String
  code : String
  rule_id : String
  message : String
  minutes : Int32
}

///|
/// A single line of the calculation trace: which rule produced which figure.
#derive(Eq, Debug)
pub(all) struct RuleTrace {
  rule_id : String
  employee_id : String
  date : String
  formula : String
}

///|
/// Daily audit result for one employee on one shift date.
#derive(Eq, Debug)
pub(all) struct DailyResult {
  employee_id : String
  name : String
  /// Shift date (`YYYY-MM-DD`), i.e. the date the shift starts.
  date : String
  day_kind : DayKind
  shift_id : String
  scheduled_minutes : Int32
  late_minutes : Int32
  early_minutes : Int32
  normal_minutes : Int32
  workday_ot_minutes : Int32
  restday_ot_minutes : Int32
  holiday_ot_minutes : Int32
  night_minutes : Int32
  missing_punch : Bool
  exceptions : Array[ExceptionItem]
  traces : Array[RuleTrace]
}

///|
/// Monthly per-employee roll-up.
#derive(Eq, Debug)
pub(all) struct MonthlySummary {
  employee_id : String
  name : String
  days_recorded : Int32
  scheduled_minutes : Int32
  normal_minutes : Int32
  late_minutes : Int32
  early_minutes : Int32
  workday_ot_minutes : Int32
  restday_ot_minutes : Int32
  holiday_ot_minutes : Int32
  night_minutes : Int32
  missing_punch_days : Int32
  exception_count : Int32
}

///|
/// Total minutes of a daily result paid as overtime (approved only).
pub fn DailyResult::total_ot(self : DailyResult) -> Int32 {
  self.workday_ot_minutes + self.restday_ot_minutes + self.holiday_ot_minutes
}

///|
/// Human-readable name of a day kind.
pub fn DayKind::label(self : DayKind) -> String {
  match self {
    Workday => "workday"
    Restday => "restday"
    Holiday => "holiday"
  }
}
