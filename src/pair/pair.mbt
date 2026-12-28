// Punch pairing: turn a raw sequence of in/out punches into worked intervals
// and report pairing anomalies (missing, orphaned or duplicated punches).
//
// Rule identifiers:
//   ATT-01  MISSING_OUT     an in-punch has no matching out-punch
//   ATT-02  ORPHAN_OUT      an out-punch has no preceding in-punch
//   ATT-03  DUPLICATE_PUNCH the same direction is recorded twice in a row
//   ATT-04  UNKNOWN_PUNCH   punch type is missing or unrecognised

///|
/// One paired worked interval [start_abs, end_abs).
#derive(Eq, Debug)
pub(all) struct Segment {
  employee_id : String
  name : String
  start_abs : Int32
  end_abs : Int32
  start_line : Int32
  end_line : Int32
}

///|
/// Result of pairing all punches of all employees.
#derive(Eq, Debug)
pub(all) struct PairResult {
  segments : Array[Segment]
  exceptions : Array[@model.ExceptionItem]
}

///|
fn exception(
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
/// Pair punches per employee. Input order does not matter: the result is
/// canonical for a given multiset of punches.
pub fn pair_punches(punches : Array[@model.Punch]) -> PairResult {
  let sorted = punches.copy()
  sorted.sort_by(fn(a, b) {
    if a.employee_id < b.employee_id {
      -1
    } else if a.employee_id > b.employee_id {
      1
    } else if a.abs_minute < b.abs_minute {
      -1
    } else if a.abs_minute > b.abs_minute {
      1
    } else if a.line < b.line {
      -1
    } else if a.line > b.line {
      1
    } else {
      0
    }
  })
  let segments : Array[Segment] = []
  let exceptions : Array[@model.ExceptionItem] = []
  let mut open : @model.Punch? = None
  let mut i = 0
  while i <= sorted.length() {
    // Close any interval still open for another employee (or at end of input).
    match open {
      Some(op) =>
        if i == sorted.length() || sorted[i].employee_id != op.employee_id {
          exceptions.push(
            exception(
              op.employee_id,
              op.date,
              "MISSING_OUT",
              "ATT-01",
              "missing out-punch after \{@timeutil.format_clock(op.minute)} in-punch; pair not closed",
              0,
            ),
          )
          open = None
        }
      None => ()
    }
    if i == sorted.length() {
      break
    }
    let p = sorted[i]
    match p.kind {
      @model.Unknown =>
        exceptions.push(
          exception(
            p.employee_id,
            p.date,
            "UNKNOWN_PUNCH",
            "ATT-04",
            "punch type is unknown; record ignored",
            0,
          ),
        )
      @model.In =>
        match open {
          None => open = Some(p)
          Some(op) =>
            if p.abs_minute - op.abs_minute <= 1 {
              exceptions.push(
                exception(
                  p.employee_id,
                  p.date,
                  "DUPLICATE_PUNCH",
                  "ATT-03",
                  "duplicate in-punch at \{@timeutil.format_clock(p.minute)}; extra record ignored",
                  0,
                ),
              )
            } else {
              // A new in-punch before the previous interval was closed:
              // keep the earlier open in-punch and flag the extra record.
              exceptions.push(
                exception(
                  p.employee_id,
                  p.date,
                  "DUPLICATE_PUNCH",
                  "ATT-03",
                  "in-punch at \{@timeutil.format_clock(p.minute)} arrived before an out-punch; kept the earlier in-punch",
                  p.abs_minute - op.abs_minute,
                ),
              )
            }
        }
      @model.Out =>
        match open {
          None =>
            exceptions.push(
              exception(
                p.employee_id,
                p.date,
                "ORPHAN_OUT",
                "ATT-02",
                "out-punch at \{@timeutil.format_clock(p.minute)} has no preceding in-punch",
                0,
              ),
            )
          Some(op) =>
            if p.abs_minute <= op.abs_minute {
              exceptions.push(
                exception(
                  p.employee_id,
                  p.date,
                  "DUPLICATE_PUNCH",
                  "ATT-03",
                  "out-punch at \{@timeutil.format_clock(p.minute)} does not advance the clock; ignored",
                  0,
                ),
              )
            } else {
              segments.push({
                employee_id: p.employee_id,
                name: if op.name != "" {
                  op.name
                } else {
                  p.name
                },
                start_abs: op.abs_minute,
                end_abs: p.abs_minute,
                start_line: op.line,
                end_line: p.line,
              })
              open = None
            }
        }
    }
    i = i + 1
  }
  { segments, exceptions, }
}

///|
/// Total worked minutes of a list of segments.
pub fn total_segment_minutes(segments : Array[Segment]) -> Int32 {
  let mut total = 0
  for s in segments {
    if s.end_abs > s.start_abs {
      total = total + (s.end_abs - s.start_abs)
    }
  }
  total
}
