// Audit engine: assign paired segments to shifts, classify calendar days and
// compute daily / monthly figures with an explicit rule trace.
//
// Rule identifiers used in the output:
//   SHIFT-01  scheduled minutes = shift span - unpaid break (minus leave)
//   ATT-05    LATE          late arrival beyond grace_late_min
//   ATT-06    EARLY_LEAVE   early departure beyond grace_early_min
//   WORK-01   normal work time capped at scheduled minutes after leave
//   OT-01     workday extension overtime
//   OT-02     rest-day overtime
//   OT-03     statutory-holiday overtime
//   OT-04     unapproved overtime is excluded from paid overtime
//   BREAK-01  break deduction threshold
//   NIGHT-01  night-shift minutes tag
//   REST-01   single continuous interval exceeds max_continuous_min
//   REST-02   rest gap between two intervals is below min_rest_min

///|
#derive(Eq, Debug)
pub(all) struct AuditResult {
  daily : Array[@model.DailyResult]
  exceptions : Array[@model.ExceptionItem]
  summaries : Array[@model.MonthlySummary]
  pair_exceptions : Array[@model.ExceptionItem]
}

///|
#derive(Eq, Debug)
struct DayKey {
  employee_id : String
  name : String
  date_index : Int32
  shift_index : Int32
}

///|
fn floor_to(value : Int32, unit : Int32) -> Int32 {
  if value <= 0 {
    0
  } else {
    value - value % unit
  }
}

///|
/// Pick the shift template whose scheduled window is closest to the segment's
/// start (allowing the shift to start on the previous day for night shifts).
/// Distance is measured to the window [start, end], so a segment that starts
/// shortly after a day shift ends is treated as overtime of that day shift
/// rather than as an early arrival for the night shift.
/// Ties are resolved deterministically: earlier candidate start wins, then the
/// template that appears first in rules.shifts.
/// Returns (shift date index, shift index in rules.shifts).
fn locate_shift(rules : @model.RuleSet, start_abs : Int32) -> (Int32, Int32) {
  let base_day = start_abs / 1440
  let mut best_day = base_day
  let mut best_shift = 0
  let mut best_start = 0
  let mut best_dist = 1000000000
  let deltas = [0, -1, 1]
  for si = 0; si < rules.shifts.length(); si = si + 1 {
    let shift = rules.shifts[si]
    let span = shift.end_min - shift.start_min
    for delta in deltas {
      let candidate_day = base_day + delta
      let candidate_start = candidate_day * 1440 + shift.start_min
      let candidate_end = candidate_start + span
      let dist = if start_abs < candidate_start {
        candidate_start - start_abs
      } else if start_abs >= candidate_end {
        start_abs - candidate_end
      } else {
        0
      }
      let better = if dist < best_dist {
        true
      } else if dist == best_dist {
        candidate_start < best_start ||
        (candidate_start == best_start && si < best_shift)
      } else {
        false
      }
      if better {
        best_dist = dist
        best_day = candidate_day
        best_shift = si
        best_start = candidate_start
      }
    }
  }
  (best_day, best_shift)
}

///|
fn day_kind_of(
  rules : @model.RuleSet,
  date : String,
  day_index : Int32,
) -> @model.DayKind {
  if rules.holidays.contains(date) {
    @model.Holiday
  } else if rules.make_up_workdays.contains(date) {
    @model.Workday
  } else if rules.workweek.contains(@timeutil.weekday_iso(day_index)) {
    @model.Workday
  } else {
    @model.Restday
  }
}

///|
fn mk_exception(
  employee_id : String,
  date : String,
  code : String,
  rule_id : String,
  message : String,
  minutes : Int32,
) -> @model.ExceptionItem {
  { employee_id, date, code, rule_id, message, minutes, }
}

///|
fn mk_trace(
  rule_id : String,
  employee_id : String,
  date : String,
  formula : String,
) -> @model.RuleTrace {
  { rule_id, employee_id, date, formula, }
}

///|
fn min_int(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// Run the full audit: patches are merged into the punch stream, punches are
/// paired, segments are grouped per employee per shift date and every figure
/// is calculated with an attached rule trace.
pub fn audit(
  rules : @model.RuleSet,
  punches : Array[@model.Punch],
  adjustments : Array[@model.Adjustment],
) -> AuditResult {
  // 1. Convert patch vouchers into synthetic punches.
  let all_punches = punches.copy()
  for adj in adjustments {
    match adj.kind {
      @model.PatchIn | @model.PatchOut => {
        let day_index = @timeutil.parse_date(adj.date) catch { _ => 0 }
        let abs_minute = day_index * 1440 + adj.minutes
        all_punches.push({
          employee_id: adj.employee_id,
          name: "",
          date: @timeutil.format_date(abs_minute / 1440),
          minute: abs_minute % 1440,
          abs_minute,
          kind: if adj.kind == @model.PatchIn {
            @model.In
          } else {
            @model.Out
          },
          device: "adjustment",
          line: adj.line,
        })
      }
      _ => ()
    }
  }
  // 2. Pair punches.
  let paired = @pair.pair_punches(all_punches)
  let exceptions : Array[@model.ExceptionItem] = []
  for e in paired.exceptions {
    exceptions.push(e)
  }
  // 3. Group segments by (employee, shift date, shift template). Two different
  // shift templates on the same calendar day are audited as separate rows.
  let keys : Array[DayKey] = []
  let key_map : Map[String, Int32] = Map([])
  // segments per key, stored as arrays of indices into paired.segments
  let grouped : Array[Array[@pair.Segment]] = []
  for seg in paired.segments {
    let (date_index, shift_index) = locate_shift(rules, seg.start_abs)
    let map_key = "\{seg.employee_id}|\{date_index}|\{shift_index}"
    match key_map.get(map_key) {
      Some(idx) => grouped[idx].push(seg)
      None => {
        key_map.set(map_key, keys.length())
        keys.push({
          employee_id: seg.employee_id,
          name: seg.name,
          date_index,
          shift_index,
        })
        grouped.push([seg])
      }
    }
  }
  let order : Array[Int32] = []
  for i = 0; i < keys.length(); i = i + 1 {
    order.push(i)
  }
  order.sort_by(fn(a, b) {
    let ka = keys[a]
    let kb = keys[b]
    if ka.date_index < kb.date_index {
      -1
    } else if ka.date_index > kb.date_index {
      1
    } else if ka.employee_id < kb.employee_id {
      -1
    } else if ka.employee_id > kb.employee_id {
      1
    } else if rules.shifts[ka.shift_index].start_min <
      rules.shifts[kb.shift_index].start_min {
      -1
    } else if rules.shifts[ka.shift_index].start_min >
      rules.shifts[kb.shift_index].start_min {
      1
    } else if ka.shift_index < kb.shift_index {
      -1
    } else if ka.shift_index > kb.shift_index {
      1
    } else {
      0
    }
  })
  let daily : Array[@model.DailyResult] = []
  // Index the earliest shift template per (employee, shift date) and the days
  // that have an open missing-punch exception, so the daily loop stays linear.
  let earliest_shift : Map[String, Int32] = Map([])
  for k in keys {
    let dk = "\{k.employee_id}|\{k.date_index}"
    match earliest_shift.get(dk) {
      None => earliest_shift.set(dk, k.shift_index)
      Some(cur) =>
        if rules.shifts[k.shift_index].start_min < rules.shifts[cur].start_min {
          earliest_shift.set(dk, k.shift_index)
        } else if rules.shifts[k.shift_index].start_min ==
          rules.shifts[cur].start_min &&
          k.shift_index < cur {
          earliest_shift.set(dk, k.shift_index)
        }
    }
  }
  let missing_days : Map[String, Bool] = Map([])
  for pe in paired.exceptions {
    if pe.code == "MISSING_OUT" || pe.code == "ORPHAN_OUT" {
      // pe.date is the exact punch date, same basis as the daily result date.
      missing_days.set("\{pe.employee_id}|\{pe.date}", true)
    }
  }
  // Bucket vouchers by (employee, shift date) once, so a large adjustment
  // file does not turn the daily loop into rows x vouchers.
  let adjustments_by_day : Map[String, Array[@model.Adjustment]] = Map([])
  for adj in adjustments {
    let adj_day = @timeutil.parse_date(adj.date) catch { _ => -1 }
    let ak = "\{adj.employee_id}|\{adj_day}"
    match adjustments_by_day.get(ak) {
      Some(items) => items.push(adj)
      None => adjustments_by_day.set(ak, [adj])
    }
  }
  for oi = 0; oi < order.length(); oi = oi + 1 {
    let idx = order[oi]
    let key = keys[idx]
    let segs = grouped[idx]
    let date = @timeutil.format_date(key.date_index)
    let shift = rules.shifts[key.shift_index]
    let shift_span = shift.end_min - shift.start_min
    let scheduled_full = shift_span - shift.break_minutes
    let scheduled_start = key.date_index * 1440 + shift.start_min
    let scheduled_end = scheduled_start + shift_span
    // Leave and approved-overtime vouchers are dated, not tied to a shift
    // template. When one employee works several shifts on the same date, the
    // vouchers apply to the earliest shift of that date only, so a 4-hour
    // leave or a 4-hour approval is never counted twice.
    let day_key = "\{key.employee_id}|\{key.date_index}"
    let owns_day_adjustments = match earliest_shift.get(day_key) {
      Some(si) => si == key.shift_index
      None => true
    }
    // Adjustments for this employee and shift date.
    let mut leave_minutes = 0
    let mut approved_ot = 0
    if owns_day_adjustments {
      match adjustments_by_day.get(day_key) {
        Some(items) =>
          for adj in items {
            match adj.kind {
              @model.Leave => leave_minutes = leave_minutes + adj.minutes
              @model.OtApproved => approved_ot = approved_ot + adj.minutes
              _ => ()
            }
          }
        None => ()
      }
    }
    leave_minutes = min_int(leave_minutes, scheduled_full)
    let scheduled = scheduled_full - leave_minutes
    // Gross worked minutes and the earliest start / latest end.
    let mut gross = 0
    let mut first_start = segs[0].start_abs
    let mut last_end = segs[0].end_abs
    let mut max_seg = 0
    for s in segs {
      let dur = s.end_abs - s.start_abs
      gross = gross + dur
      if s.start_abs < first_start {
        first_start = s.start_abs
      }
      if s.end_abs > last_end {
        last_end = s.end_abs
      }
      if dur > max_seg {
        max_seg = dur
      }
    }
    let break_deduction = if shift.break_minutes > 0 &&
      gross >= shift.break_threshold_min {
      shift.break_minutes
    } else {
      0
    }
    let net_worked = gross - break_deduction
    let day_kind = day_kind_of(rules, date, key.date_index)
    // Late / early only apply to scheduled workdays; rest-day and holiday
    // attendance is overtime regardless of the clock.
    let late = if day_kind == @model.Workday {
      let late_raw = first_start - scheduled_start - rules.grace_late_min
      if late_raw > 0 {
        late_raw
      } else {
        0
      }
    } else {
      0
    }
    let early = if day_kind == @model.Workday {
      let early_raw = scheduled_end - last_end - rules.grace_early_min
      if early_raw > 0 {
        early_raw
      } else {
        0
      }
    } else {
      0
    }
    // Overtime split by day kind.
    let mut normal = 0
    let mut raw_ot = 0
    let mut ot_rule = "OT-01"
    match day_kind {
      @model.Workday => {
        normal = min_int(net_worked, scheduled)
        raw_ot = if net_worked > scheduled { net_worked - scheduled } else { 0 }
        ot_rule = "OT-01"
      }
      @model.Restday => {
        normal = 0
        raw_ot = net_worked
        ot_rule = "OT-02"
      }
      @model.Holiday => {
        normal = 0
        raw_ot = net_worked
        ot_rule = "OT-03"
      }
    }
    let ot_rounded = floor_to(raw_ot, rules.rounding_min)
    let ot_paid = min_int(ot_rounded, approved_ot)
    let ot_unapproved = ot_rounded - ot_paid
    let workday_ot = if day_kind == @model.Workday { ot_paid } else { 0 }
    let restday_ot = if day_kind == @model.Restday { ot_paid } else { 0 }
    let holiday_ot = if day_kind == @model.Holiday { ot_paid } else { 0 }
    // Night minutes: overlap of each segment with the nightly window.
    let mut night_raw = 0
    for s in segs {
      night_raw = night_raw +
        @timeutil.night_overlap(
          s.start_abs,
          s.end_abs,
          rules.night_start_min,
          rules.night_end_min,
        )
    }
    let night = min_int(night_raw, net_worked)
    // Per-day exceptions and traces.
    let day_exceptions : Array[@model.ExceptionItem] = []
    let traces : Array[@model.RuleTrace] = []
    traces.push(
      mk_trace(
        "SHIFT-01",
        key.employee_id,
        date,
        "shift=\{shift.id} \{@timeutil.format_clock(shift.start_min)}-\{@timeutil.format_clock(shift.end_min)} span=\{shift_span}m break=\{break_deduction}m leave=\{leave_minutes}m -> scheduled=\{scheduled}m",
      ),
    )
    if late > 0 {
      let ex = mk_exception(
        key.employee_id,
        date,
        "LATE",
        "ATT-05",
        "arrived \{late}m late beyond grace \{rules.grace_late_min}m",
        late,
      )
      day_exceptions.push(ex)
      traces.push(
        mk_trace(
          "ATT-05",
          key.employee_id,
          date,
          "first_in=\{@timeutil.format_clock(first_start % 1440)} scheduled_start=\{@timeutil.format_clock(shift.start_min)} grace=\{rules.grace_late_min}m -> late=\{late}m",
        ),
      )
    }
    if early > 0 {
      let ex = mk_exception(
        key.employee_id,
        date,
        "EARLY_LEAVE",
        "ATT-06",
        "left \{early}m early beyond grace \{rules.grace_early_min}m",
        early,
      )
      day_exceptions.push(ex)
      traces.push(
        mk_trace(
          "ATT-06",
          key.employee_id,
          date,
          "last_out=\{@timeutil.format_clock(last_end % 1440)} scheduled_end=\{@timeutil.format_clock(shift.end_min % 1440)} grace=\{rules.grace_early_min}m -> early=\{early}m",
        ),
      )
    }
    if max_seg > rules.max_continuous_min {
      day_exceptions.push(
        mk_exception(
          key.employee_id,
          date,
          "LONG_SHIFT",
          "REST-01",
          "continuous interval of \{max_seg}m exceeds the limit \{rules.max_continuous_min}m",
          max_seg - rules.max_continuous_min,
        ),
      )
    }
    traces.push(
      mk_trace(
        "WORK-01",
        key.employee_id,
        date,
        "gross=\{gross}m break=-\{break_deduction}m (threshold=\{shift.break_threshold_min}m) net=\{net_worked}m cap=\{scheduled}m -> normal=\{normal}m",
      ),
    )
    if ot_rounded > 0 {
      traces.push(
        mk_trace(
          ot_rule,
          key.employee_id,
          date,
          "day_kind=\{day_kind.label()} raw_ot=\{raw_ot}m round_down=\{rules.rounding_min}m -> ot=\{ot_rounded}m approved=\{approved_ot}m paid=\{ot_paid}m",
        ),
      )
    }
    if ot_unapproved > 0 {
      day_exceptions.push(
        mk_exception(
          key.employee_id,
          date,
          "UNAPPROVED_OVERTIME",
          "OT-04",
          "\{ot_unapproved}m overtime has no approval voucher and is not paid",
          ot_unapproved,
        ),
      )
    }
    if night > 0 {
      traces.push(
        mk_trace(
          "NIGHT-01",
          key.employee_id,
          date,
          "overlap with \{@timeutil.format_clock(rules.night_start_min)}-\{@timeutil.format_clock(rules.night_end_min)} -> night=\{night}m (tag, not additive)",
        ),
      )
    }
    // Missing punch flag comes from the pairing stage for the same employee/date.
    let missing_punch = missing_days.contains("\{key.employee_id}|\{date}")
    for e in day_exceptions {
      exceptions.push(e)
    }
    daily.push({
      employee_id: key.employee_id,
      name: key.name,
      date,
      day_kind,
      shift_id: shift.id,
      scheduled_minutes: scheduled,
      late_minutes: late,
      early_minutes: early,
      normal_minutes: normal,
      workday_ot_minutes: workday_ot,
      restday_ot_minutes: restday_ot,
      holiday_ot_minutes: holiday_ot,
      night_minutes: night,
      missing_punch,
      exceptions: day_exceptions,
      traces,
    })
  }
  // 4. Rest-gap check across consecutive intervals of the same employee.
  let sorted_segs = paired.segments.copy()
  sorted_segs.sort_by(fn(a, b) {
    if a.employee_id < b.employee_id {
      -1
    } else if a.employee_id > b.employee_id {
      1
    } else if a.start_abs < b.start_abs {
      -1
    } else if a.start_abs > b.start_abs {
      1
    } else {
      0
    }
  })
  for i = 1; i < sorted_segs.length(); i = i + 1 {
    let prev = sorted_segs[i - 1]
    let cur = sorted_segs[i]
    if prev.employee_id == cur.employee_id {
      let gap = cur.start_abs - prev.end_abs
      // Only check the rest between different shift dates; gaps inside one
      // shift date are split-shift breaks, not daily rest.
      let different_day = prev.start_abs / 1440 != cur.start_abs / 1440
      if different_day && gap >= 0 && gap < rules.min_rest_min {
        exceptions.push(
          mk_exception(
            cur.employee_id,
            @timeutil.format_date(cur.start_abs / 1440),
            "INSUFFICIENT_REST",
            "REST-02",
            "rest gap of \{gap}m is below the minimum \{rules.min_rest_min}m",
            gap,
          ),
        )
      }
    }
  }
  // 5. Sort exceptions deterministically.
  exceptions.sort_by(fn(a, b) {
    if a.date < b.date {
      -1
    } else if a.date > b.date {
      1
    } else if a.employee_id < b.employee_id {
      -1
    } else if a.employee_id > b.employee_id {
      1
    } else if a.code < b.code {
      -1
    } else if a.code > b.code {
      1
    } else {
      0
    }
  })
  // 6. Monthly summary per employee.
  let summaries = summarize(daily, exceptions)
  { daily, exceptions, summaries, pair_exceptions: paired.exceptions, }
}

///|
/// Roll daily results up per employee.
pub fn summarize(
  daily : Array[@model.DailyResult],
  exceptions : Array[@model.ExceptionItem],
) -> Array[@model.MonthlySummary] {
  let ids : Array[String] = []
  let names : Array[String] = []
  let days_recorded : Array[Int32] = []
  let scheduled : Array[Int32] = []
  let normal : Array[Int32] = []
  let late : Array[Int32] = []
  let early : Array[Int32] = []
  let wd_ot : Array[Int32] = []
  let rd_ot : Array[Int32] = []
  let hol_ot : Array[Int32] = []
  let night : Array[Int32] = []
  let missing_days : Array[Int32] = []
  let exc_counts : Array[Int32] = []
  let index_of : Map[String, Int32] = Map([])
  for d in daily {
    let idx = match index_of.get(d.employee_id) {
      Some(i) => i
      None => {
        let i = ids.length()
        index_of.set(d.employee_id, i)
        ids.push(d.employee_id)
        names.push("")
        days_recorded.push(0)
        scheduled.push(0)
        normal.push(0)
        late.push(0)
        early.push(0)
        wd_ot.push(0)
        rd_ot.push(0)
        hol_ot.push(0)
        night.push(0)
        missing_days.push(0)
        exc_counts.push(0)
        i
      }
    }
    if d.name != "" {
      names[idx] = d.name
    }
    days_recorded[idx] = days_recorded[idx] + 1
    scheduled[idx] = scheduled[idx] + d.scheduled_minutes
    normal[idx] = normal[idx] + d.normal_minutes
    late[idx] = late[idx] + d.late_minutes
    early[idx] = early[idx] + d.early_minutes
    wd_ot[idx] = wd_ot[idx] + d.workday_ot_minutes
    rd_ot[idx] = rd_ot[idx] + d.restday_ot_minutes
    hol_ot[idx] = hol_ot[idx] + d.holiday_ot_minutes
    night[idx] = night[idx] + d.night_minutes
    if d.missing_punch {
      missing_days[idx] = missing_days[idx] + 1
    }
  }
  for e in exceptions {
    match index_of.get(e.employee_id) {
      Some(i) => exc_counts[i] = exc_counts[i] + 1
      None => ()
    }
  }
  let out : Array[@model.MonthlySummary] = []
  for i = 0; i < ids.length(); i = i + 1 {
    out.push({
      employee_id: ids[i],
      name: names[i],
      days_recorded: days_recorded[i],
      scheduled_minutes: scheduled[i],
      normal_minutes: normal[i],
      late_minutes: late[i],
      early_minutes: early[i],
      workday_ot_minutes: wd_ot[i],
      restday_ot_minutes: rd_ot[i],
      holiday_ot_minutes: hol_ot[i],
      night_minutes: night[i],
      missing_punch_days: missing_days[i],
      exception_count: exc_counts[i],
    })
  }
  out
}
