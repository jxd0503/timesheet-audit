// Blackbox tests for the audit engine.

///|
fn test_rules() -> @model.RuleSet {
  {
    name: "test",
    shifts: [
      {
        id: "day",
        name: "day",
        start_min: 510,
        end_min: 1050,
        break_minutes: 60,
        break_threshold_min: 360,
      },
      {
        id: "night",
        name: "night",
        start_min: 1320,
        end_min: 1800,
        break_minutes: 60,
        break_threshold_min: 360,
      },
    ],
    default_shift: "day",
    grace_late_min: 5,
    grace_early_min: 5,
    rounding_min: 15,
    night_start_min: 1320,
    night_end_min: 360,
    min_rest_min: 660,
    max_continuous_min: 720,
    workweek: [1, 2, 3, 4, 5],
    holidays: ["2026-12-25"],
    make_up_workdays: ["2026-12-26"],
  }
}

///|
fn punch(
  id : String,
  date : String,
  clock : String,
  kind : @model.PunchKind,
  line : Int32,
) -> @model.Punch {
  let (d, minute, abs_minute) = @timeutil.parse_timestamp(date + " " + clock) catch {
    _ => abort("bad fixture")
  }
  {
    employee_id: id,
    name: "N",
    date: d,
    minute,
    abs_minute,
    kind,
    device: "t",
    line,
  }
}

///|
fn adjust(
  id : String,
  date : String,
  kind : @model.AdjustmentKind,
  minutes : Int32,
) -> @model.Adjustment {
  { employee_id: id, date, kind, minutes, note: "", line: 1, }
}

///|
test "full day is normal time without overtime" {
  let punches = [
    punch("E1", "2026-12-28", "08:30", @model.In, 2),
    punch("E1", "2026-12-28", "17:30", @model.Out, 3),
  ]
  let r = @compute.audit(test_rules(), punches, [])
  assert_eq(r.daily.length(), 1)
  let d = r.daily[0]
  assert_eq(d.day_kind, @model.Workday)
  assert_eq(d.scheduled_minutes, 480)
  assert_eq(d.normal_minutes, 480)
  assert_eq(d.total_ot(), 0)
  assert_eq(d.late_minutes, 0)
  assert_eq(d.early_minutes, 0)
  assert_eq(d.night_minutes, 0)
}

///|
test "late arrival beyond grace is deducted from normal time" {
  let punches = [
    punch("E1", "2026-12-28", "08:40", @model.In, 2),
    punch("E1", "2026-12-28", "17:30", @model.Out, 3),
  ]
  let r = @compute.audit(test_rules(), punches, [])
  let d = r.daily[0]
  assert_eq(d.late_minutes, 5)
  assert_eq(d.normal_minutes, 470)
  assert_true(
    r.exceptions.any(fn(e) { e.code == "LATE" && e.rule_id == "ATT-05" }),
  )
}

///|
test "night shift is attributed to its start date and tagged" {
  let punches = [
    punch("E1", "2026-12-28", "22:00", @model.In, 2),
    punch("E1", "2026-12-29", "06:00", @model.Out, 3),
  ]
  let r = @compute.audit(test_rules(), punches, [])
  assert_eq(r.daily.length(), 1)
  let d = r.daily[0]
  assert_eq(d.date, "2026-12-28")
  assert_eq(d.shift_id, "night")
  assert_eq(d.normal_minutes, 420)
  assert_eq(d.night_minutes, 420)
  assert_eq(d.late_minutes, 0)
}

///|
test "rest day overtime needs approval to be paid" {
  let punches = [
    punch("E1", "2026-12-27", "09:00", @model.In, 2),
    punch("E1", "2026-12-27", "13:00", @model.Out, 3),
  ]
  let unpaid = @compute.audit(test_rules(), punches, [])
  assert_eq(unpaid.daily[0].day_kind, @model.Restday)
  assert_eq(unpaid.daily[0].restday_ot_minutes, 0)
  assert_eq(unpaid.daily[0].late_minutes, 0)
  assert_true(
    unpaid.exceptions.any(fn(e) {
      e.code == "UNAPPROVED_OVERTIME" && e.minutes == 240
    }),
  )
  let paid = @compute.audit(test_rules(), punches, [
    adjust("E1", "2026-12-27", @model.OtApproved, 240),
  ])
  assert_eq(paid.daily[0].restday_ot_minutes, 240)
  assert_eq(paid.exceptions.length(), 0)
}

///|
test "workday overtime is rounded down and requires approval" {
  let punches = [
    punch("E1", "2026-12-28", "08:30", @model.In, 2),
    punch("E1", "2026-12-28", "17:30", @model.Out, 3),
    punch("E1", "2026-12-28", "18:00", @model.In, 4),
    punch("E1", "2026-12-28", "19:20", @model.Out, 5),
  ]
  let r = @compute.audit(test_rules(), punches, [
    adjust("E1", "2026-12-28", @model.OtApproved, 80),
  ])
  let d = r.daily[0]
  // 80 minutes of extension rounded down to the 15-minute unit = 75.
  assert_eq(d.workday_ot_minutes, 75)
  assert_eq(d.normal_minutes, 480)
  assert_eq(r.exceptions.length(), 0)
}

///|
test "statutory holiday and make-up workday classification" {
  let holiday_punches = [
    punch("E1", "2026-12-25", "08:30", @model.In, 2),
    punch("E1", "2026-12-25", "17:30", @model.Out, 3),
  ]
  let holiday = @compute.audit(test_rules(), holiday_punches, [
    adjust("E1", "2026-12-25", @model.OtApproved, 480),
  ])
  assert_eq(holiday.daily[0].day_kind, @model.Holiday)
  assert_eq(holiday.daily[0].holiday_ot_minutes, 480)
  assert_eq(holiday.daily[0].normal_minutes, 0)
  let makeup_punches = [
    punch("E1", "2026-12-26", "08:30", @model.In, 2),
    punch("E1", "2026-12-26", "17:30", @model.Out, 3),
  ]
  let makeup = @compute.audit(test_rules(), makeup_punches, [])
  assert_eq(makeup.daily[0].day_kind, @model.Workday)
  assert_eq(makeup.daily[0].normal_minutes, 480)
  assert_eq(makeup.daily[0].restday_ot_minutes, 0)
}

///|
test "patch voucher repairs a missing out-punch" {
  let punches = [punch("E1", "2026-12-28", "08:30", @model.In, 2)]
  let unpatched = @compute.audit(test_rules(), punches, [])
  assert_eq(unpatched.daily.length(), 0)
  assert_true(unpatched.exceptions.any(fn(e) { e.code == "MISSING_OUT" }))
  let patched = @compute.audit(test_rules(), punches, [
    adjust("E1", "2026-12-28", @model.PatchOut, 1050),
  ])
  assert_eq(patched.daily.length(), 1)
  assert_eq(patched.daily[0].normal_minutes, 480)
  assert_eq(patched.exceptions.length(), 0)
}

///|
test "monthly summary aggregates daily results" {
  let punches = [
    punch("E1", "2026-12-28", "08:30", @model.In, 2),
    punch("E1", "2026-12-28", "17:30", @model.Out, 3),
    punch("E1", "2026-12-29", "08:30", @model.In, 4),
    punch("E1", "2026-12-29", "17:30", @model.Out, 5),
  ]
  let r = @compute.audit(test_rules(), punches, [])
  assert_eq(r.summaries.length(), 1)
  assert_eq(r.summaries[0].days_recorded, 2)
  assert_eq(r.summaries[0].normal_minutes, 960)
  assert_eq(r.summaries[0].scheduled_minutes, 960)
}

///|
test "two different shifts on the same date produce two rows" {
  let punches = [
    punch("E1", "2026-12-28", "08:30", @model.In, 2),
    punch("E1", "2026-12-28", "17:30", @model.Out, 3),
    punch("E1", "2026-12-28", "22:00", @model.In, 4),
    punch("E1", "2026-12-29", "06:00", @model.Out, 5),
  ]
  let r = @compute.audit(test_rules(), punches, [])
  assert_eq(r.daily.length(), 2)
  assert_eq(r.daily[0].shift_id, "day")
  assert_eq(r.daily[0].normal_minutes, 480)
  assert_eq(r.daily[0].night_minutes, 0)
  assert_eq(r.daily[1].shift_id, "night")
  assert_eq(r.daily[1].date, "2026-12-28")
  assert_eq(r.daily[1].normal_minutes, 420)
  assert_eq(r.daily[1].night_minutes, 420)
  assert_eq(r.summaries[0].days_recorded, 2)
  assert_eq(r.summaries[0].normal_minutes, 900)
}

///|
test "dated leave applies only to the earliest shift of a multi-shift day" {
  let punches = [
    punch("E1", "2026-12-28", "08:30", @model.In, 2),
    punch("E1", "2026-12-28", "17:30", @model.Out, 3),
    punch("E1", "2026-12-28", "22:00", @model.In, 4),
    punch("E1", "2026-12-29", "06:00", @model.Out, 5),
  ]
  let r = @compute.audit(test_rules(), punches, [
    adjust("E1", "2026-12-28", @model.Leave, 60),
  ])
  assert_eq(r.daily[0].scheduled_minutes, 420)
  assert_eq(r.daily[1].scheduled_minutes, 420)
  assert_eq(r.daily[0].normal_minutes, 420)
  assert_eq(r.daily[1].normal_minutes, 420)
}

///|
test "overlapping shifts tie-break by earlier start then rule order" {
  let base = test_rules()
  let rules = {
    ..base,
    shifts: [
      {
        id: "late",
        name: "late",
        start_min: 600,
        end_min: 1080,
        break_minutes: 60,
        break_threshold_min: 360,
      },
      {
        id: "early",
        name: "early",
        start_min: 480,
        end_min: 960,
        break_minutes: 60,
        break_threshold_min: 360,
      },
    ],
    default_shift: "early",
  }
  // 09:00 is 60 minutes before both windows, so the earlier start wins even
  // though "late" is listed first.
  let punches = [
    punch("E1", "2026-12-28", "09:00", @model.In, 2),
    punch("E1", "2026-12-28", "16:00", @model.Out, 3),
  ]
  let r = @compute.audit(rules, punches, [])
  assert_eq(r.daily.length(), 1)
  assert_eq(r.daily[0].shift_id, "early")
  // Same start: the template listed first keeps the day.
  let same = {
    ..rules,
    shifts: [
      {
        id: "first",
        name: "first",
        start_min: 510,
        end_min: 1050,
        break_minutes: 60,
        break_threshold_min: 360,
      },
      {
        id: "second",
        name: "second",
        start_min: 510,
        end_min: 1050,
        break_minutes: 60,
        break_threshold_min: 360,
      },
    ],
    default_shift: "first",
  }
  let r2 = @compute.audit(same, punches, [])
  assert_eq(r2.daily[0].shift_id, "first")
}

///|
test "audit result is independent of punch input order" {
  let punches = [
    punch("E2", "2026-12-28", "08:30", @model.In, 2),
    punch("E2", "2026-12-28", "17:30", @model.Out, 3),
    punch("E1", "2026-12-28", "22:00", @model.In, 4),
    punch("E1", "2026-12-29", "06:00", @model.Out, 5),
    punch("E1", "2026-12-27", "09:00", @model.In, 6),
    punch("E1", "2026-12-27", "13:00", @model.Out, 7),
    punch("E3", "2026-12-28", "08:40", @model.In, 8),
    punch("E3", "2026-12-28", "17:20", @model.Out, 9),
  ]
  let adjustments = [
    adjust("E1", "2026-12-27", @model.OtApproved, 240),
    adjust("E2", "2026-12-28", @model.OtApproved, 60),
    adjust("E2", "2026-12-28", @model.Leave, 60),
  ]
  let forward = @compute.audit(test_rules(), punches, adjustments)
  let reversed_punches = []
  for i = punches.length() - 1; i >= 0; i = i - 1 {
    reversed_punches.push(punches[i])
  }
  let reversed_adj = []
  for i = adjustments.length() - 1; i >= 0; i = i - 1 {
    reversed_adj.push(adjustments[i])
  }
  let backward = @compute.audit(test_rules(), reversed_punches, reversed_adj)
  assert_eq(forward, backward)
}

///|
test "summary equals aggregation of daily rows and exceptions" {
  let punches = [
    punch("E1", "2026-12-28", "08:40", @model.In, 2),
    punch("E1", "2026-12-28", "19:20", @model.Out, 3),
    punch("E1", "2026-12-29", "08:30", @model.In, 4),
    punch("E1", "2026-12-29", "17:20", @model.Out, 5),
    punch("E2", "2026-12-27", "09:00", @model.In, 6),
    punch("E2", "2026-12-27", "13:00", @model.Out, 7),
    punch("E3", "2026-12-28", "08:30", @model.In, 8),
  ]
  let adjustments = [
    adjust("E1", "2026-12-28", @model.OtApproved, 60),
    adjust("E1", "2026-12-29", @model.Leave, 30),
    adjust("E2", "2026-12-27", @model.OtApproved, 240),
  ]
  let r = @compute.audit(test_rules(), punches, adjustments)
  for s in r.summaries {
    let mut name = ""
    let mut days_recorded = 0
    let mut scheduled_minutes = 0
    let mut normal_minutes = 0
    let mut late_minutes = 0
    let mut early_minutes = 0
    let mut workday_ot_minutes = 0
    let mut restday_ot_minutes = 0
    let mut holiday_ot_minutes = 0
    let mut night_minutes = 0
    let mut missing_punch_days = 0
    let mut exception_count = 0
    for d in r.daily {
      if d.employee_id == s.employee_id {
        if d.name != "" {
          name = d.name
        }
        days_recorded = days_recorded + 1
        scheduled_minutes = scheduled_minutes + d.scheduled_minutes
        normal_minutes = normal_minutes + d.normal_minutes
        late_minutes = late_minutes + d.late_minutes
        early_minutes = early_minutes + d.early_minutes
        workday_ot_minutes = workday_ot_minutes + d.workday_ot_minutes
        restday_ot_minutes = restday_ot_minutes + d.restday_ot_minutes
        holiday_ot_minutes = holiday_ot_minutes + d.holiday_ot_minutes
        night_minutes = night_minutes + d.night_minutes
        if d.missing_punch {
          missing_punch_days = missing_punch_days + 1
        }
      }
    }
    for e in r.exceptions {
      if e.employee_id == s.employee_id {
        exception_count = exception_count + 1
      }
    }
    let expected : @model.MonthlySummary = {
      employee_id: s.employee_id,
      name,
      days_recorded,
      scheduled_minutes,
      normal_minutes,
      late_minutes,
      early_minutes,
      workday_ot_minutes,
      restday_ot_minutes,
      holiday_ot_minutes,
      night_minutes,
      missing_punch_days,
      exception_count,
    }
    assert_eq(s, expected)
  }
}
