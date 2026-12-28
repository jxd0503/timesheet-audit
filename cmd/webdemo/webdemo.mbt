///|
fn run_both(
  punches_text : String,
  rules_text : String,
  adjust_text : String,
) -> (@compute.AuditResult, @model.RuleSet) raise {
  let rules = @parse.parse_rules(rules_text)
  let punches = @parse.parse_punches(punches_text)
  let adjustments : Array[@model.Adjustment] = if adjust_text.trim().length() >
    0 {
    @parse.parse_adjustments(adjust_text)
  } else {
    []
  }
  let result = @compute.audit(rules, punches, adjustments)
  (result, rules)
}

///|
#export_name("run_json")
pub fn run_json(
  punches_text : String,
  rules_text : String,
  adjust_text : String,
) -> String {
  let (result, rules) = run_both(punches_text, rules_text, adjust_text) catch {
    @parse.ParseError(message) =>
      return "{\"error\":\"" + @report.json_escape(message) + "\"}"
    _ => return "{\"error\":\"run failed\"}"
  }
  @report.result_json(rules, result)
}

///|
#export_name("run_audit_md")
pub fn run_audit_md(
  punches_text : String,
  rules_text : String,
  adjust_text : String,
) -> String {
  let (result, rules) = run_both(punches_text, rules_text, adjust_text) catch {
    @parse.ParseError(message) => return "error: " + message
    _ => return "run failed"
  }
  @report.audit_markdown(rules, result)
}
