///|
test "json_escape escapes quotes, backslashes and control characters" {
  assert_eq(@report.json_escape("a\"b\\c\nd\te"), "a\\\"b\\\\c\\nd\\te")
}
