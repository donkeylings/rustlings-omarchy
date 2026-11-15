.pragma library

// Error-handling arc: first Result for invalid input, then Option for overflow.
var lessons = [
  {
    id: "intermediate-parse-age", topic: "Result and parsing", difficulty: "intermediate",
    prerequisites: ["beginner-first-word-borrow"],
    goal: "Convert user text into a number and return an explicit error when parsing fails.",
    title: "Parse an age",
    description: "Trim surrounding whitespace and parse an age as u8. Return Err(\"invalid age\") for empty, nonnumeric, negative, or out-of-range input.",
    example: "parse_age(\" 42 \" ) → Ok(42)",
    hint: "Call trim().parse::<u8>() and map the parse error to the requested String.",
    source: "pub fn parse_age(text: &str) -> Result<u8, String> {\n    // TODO: parse the trimmed input or return an explicit error.\n    todo!()\n}\n",
    tests: "#[test]\nfn valid() { assert_eq!(parse_age(\" 42 \"), Ok(42)); }\n#[test]\nfn zero_and_max() { assert_eq!(parse_age(\"0\"), Ok(0)); assert_eq!(parse_age(\"255\"), Ok(255)); }\n#[test]\nfn invalid() { for text in [\"\", \"abc\", \"-1\", \"256\"] { assert_eq!(parse_age(text), Err(String::from(\"invalid age\"))); } }"
  },
  {
    id: "intermediate-checked-sum", topic: "Option and overflow", difficulty: "intermediate",
    prerequisites: ["intermediate-parse-age"],
    goal: "Use checked arithmetic and propagate failure with Option.",
    title: "Sum without overflow",
    description: "Sum a slice of i32 values. Return None if any addition overflows; otherwise return Some(total). An empty slice sums to zero.",
    example: "checked_sum(&[2, 3]) → Some(5)",
    hint: "Start at zero and assign total = total.checked_add(value)? for each value.",
    source: "pub fn checked_sum(values: &[i32]) -> Option<i32> {\n    // TODO: use checked_add and propagate overflow.\n    todo!()\n}\n",
    tests: "#[test]\nfn normal() { assert_eq!(checked_sum(&[2, -3, 4]), Some(3)); }\n#[test]\nfn empty() { assert_eq!(checked_sum(&[]), Some(0)); }\n#[test]\nfn overflow() { assert_eq!(checked_sum(&[i32::MAX, 1]), None); assert_eq!(checked_sum(&[i32::MIN, -1]), None); }"
  }
]
