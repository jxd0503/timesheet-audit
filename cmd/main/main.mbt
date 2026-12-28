// Command line entry point for timesheet-audit.
//
// Usage:
//   tsa compute --punches <punches.csv> --rules <rules.json>
//               [--adjust <adjustments.csv>] [--out <dir>] [--format csv|json] [--quiet]

///|
fn usage() -> String {
  "Usage:\n" +
  "  tsa compute --punches <punches.csv> --rules <rules.json> [--adjust <adjustments.csv>] [--out <dir>] [--format csv|json] [--quiet]\n" +
  "\n" +
  "Writes into <dir> (default: out):\n" +
  "  daily.csv        per-employee per-day work, overtime and night minutes\n" +
  "  exceptions.csv   anomalies with rule ids (late, missing punch, unapproved overtime, ...)\n" +
  "  summary.csv      monthly roll-up per employee\n" +
  "  audit.md         human-readable calculation trace\n" +
  "With --format json a single result.json is written instead (daily rows with nested\n" +
  "exceptions and traces, top-level exceptions and monthly summaries).\n" +
  "\n" +
  "Exit codes: 0 ok, 1 input/parse error, 2 usage error"
}

///|
async fn run_compute(
  punches_path : String,
  rules_path : String,
  adjust_path : String,
  out_dir : String,
  format : String,
  quiet : Bool,
) -> Unit {
  let rules_text = @fs.read_text(rules_path)
  let rules = @parse.parse_rules(rules_text)
  let punches_text = @fs.read_text(punches_path)
  let punches = @parse.parse_punches(punches_text)
  let adjustments : Array[@model.Adjustment] = if adjust_path != "" {
    let adjust_text = @fs.read_text(adjust_path)
    @parse.parse_adjustments(adjust_text)
  } else {
    []
  }
  let result = @compute.audit(rules, punches, adjustments)
  @fs.mkdir(out_dir, recursive=true, allow_existing=true)
  if format == "json" {
    @fs.write_text(out_dir + "/result.json", @report.result_json(rules, result))
  } else {
    @fs.write_text(out_dir + "/daily.csv", @report.daily_csv(result.daily))
    @fs.write_text(
      out_dir + "/exceptions.csv",
      @report.exceptions_csv(result.exceptions),
    )
    @fs.write_text(
      out_dir + "/summary.csv",
      @report.summary_csv(result.summaries),
    )
    @fs.write_text(out_dir + "/audit.md", @report.audit_markdown(rules, result))
  }
  if !quiet {
    let mut total_normal = 0
    let mut total_ot = 0
    let mut total_night = 0
    for d in result.daily {
      total_normal = total_normal + d.normal_minutes
      total_ot = total_ot +
        d.workday_ot_minutes +
        d.restday_ot_minutes +
        d.holiday_ot_minutes
      total_night = total_night + d.night_minutes
    }
    println(
      "timesheet-audit: \{result.daily.length()} day rows, \{result.exceptions.length()} exceptions",
    )
    println(
      "  normal=\{total_normal}m paid_ot=\{total_ot}m night=\{total_night}m",
    )
    if format == "json" {
      println("  wrote \{out_dir}/result.json")
    } else {
      println(
        "  wrote \{out_dir}/daily.csv, exceptions.csv, summary.csv, audit.md",
      )
    }
  }
}

///|
async fn main {
  let argv = @env.args()
  if argv.length() < 2 || argv[1] != "compute" {
    if argv.length() >= 2 &&
      (argv[1] == "--help" || argv[1] == "-h" || argv[1] == "help") {
      println(usage())
    } else {
      println(usage())
      @env.exit(2)
    }
    return
  }
  let mut punches_path = ""
  let mut rules_path = ""
  let mut adjust_path = ""
  let mut out_dir = "out"
  let mut format = "csv"
  let mut quiet = false
  let mut i = 2
  let mut usage_error = false
  while i < argv.length() {
    match argv[i] {
      "--punches" =>
        if i + 1 < argv.length() {
          punches_path = argv[i + 1]
          i = i + 2
        } else {
          usage_error = true
          break
        }
      "--rules" =>
        if i + 1 < argv.length() {
          rules_path = argv[i + 1]
          i = i + 2
        } else {
          usage_error = true
          break
        }
      "--adjust" =>
        if i + 1 < argv.length() {
          adjust_path = argv[i + 1]
          i = i + 2
        } else {
          usage_error = true
          break
        }
      "--out" =>
        if i + 1 < argv.length() {
          out_dir = argv[i + 1]
          i = i + 2
        } else {
          usage_error = true
          break
        }
      "--format" =>
        if i + 1 < argv.length() {
          format = argv[i + 1]
          i = i + 2
        } else {
          usage_error = true
          break
        }
      "--quiet" => {
        quiet = true
        i = i + 1
      }
      other => {
        println("unknown argument: \{other}")
        usage_error = true
        break
      }
    }
  }
  if format != "csv" && format != "json" {
    println("unknown format: \{format} (expected csv or json)")
    usage_error = true
  }
  if usage_error || punches_path == "" || rules_path == "" {
    println(usage())
    @env.exit(2)
    return
  }
  run_compute(punches_path, rules_path, adjust_path, out_dir, format, quiet) catch {
    @parse.ParseError(message) => {
      println("error: \{message}")
      @env.exit(1)
    }
    other => {
      println("error: \{other}")
      @env.exit(1)
    }
  }
}
