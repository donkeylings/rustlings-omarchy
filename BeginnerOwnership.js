.pragma library

// A short learning-path arc: take ownership, borrow immutably, then borrow mutably.
var lessons = [
  {
    id: "beginner-owned-exclamation", topic: "Ownership", difficulty: "beginner",
    prerequisites: ["static-greeting"],
    goal: "Take ownership of a String and return the modified value.",
    title: "Make it excited",
    description: "Take an owned String and append one exclamation mark. Keep all existing text, including Unicode characters.",
    example: "excite(String::from(\"Rust\")) → \"Rust!\"",
    hint: "Make the parameter mut, call push('!'), then return the String.",
    source: "pub fn excite(text: String) -> String {\n    // TODO: append one exclamation mark to the owned String.\n    todo!()\n}\n",
    tests: "#[test]\nfn word() { assert_eq!(excite(String::from(\"Rust\")), \"Rust!\"); }\n#[test]\nfn empty() { assert_eq!(excite(String::new()), \"!\"); }\n#[test]\nfn unicode() { assert_eq!(excite(String::from(\"å\")), \"å!\"); }"
  },
  {
    id: "beginner-first-word-borrow", topic: "Borrowing", difficulty: "beginner",
    prerequisites: ["beginner-owned-exclamation"],
    goal: "Return a borrowed slice without taking ownership of the input.",
    title: "Borrow the first word",
    description: "Return the first whitespace-separated word from a borrowed string, or an empty slice if there is none. The original string must remain usable by its caller.",
    example: "first_word(\"  hello Rust  \") → \"hello\"",
    hint: "split_whitespace().next() returns an Option<&str>; use unwrap_or(\"\") for empty input.",
    source: "pub fn first_word(text: &str) -> &str {\n    // TODO: return a slice borrowed from text.\n    todo!()\n}\n",
    tests: "#[test]\nfn first() { let text = String::from(\"  hello Rust  \" ); assert_eq!(first_word(&text), \"hello\"); assert_eq!(text, \"  hello Rust  \" ); }\n#[test]\nfn empty() { assert_eq!(first_word(\"  \") , \"\"); }\n#[test]\nfn unicode() { assert_eq!(first_word(\"åä öö\"), \"åä\"); }"
  },
  {
    id: "beginner-mutable-borrow", topic: "Mutable borrowing", difficulty: "beginner",
    prerequisites: ["beginner-first-word-borrow"],
    goal: "Change a String through a mutable reference and keep ownership with the caller.",
    title: "Append through a borrow",
    description: "Append the suffix to text in place. The function returns nothing; the caller retains and can reuse the String.",
    example: "let mut s = String::from(\"rust\"); append_suffix(&mut s, \"ling\") → s is \"rustling\"",
    hint: "Call push_str(suffix) on the &mut String. Do not replace the caller's value.",
    source: "pub fn append_suffix(text: &mut String, suffix: &str) {\n    // TODO: append suffix to text in place.\n    todo!()\n}\n",
    tests: "#[test]\nfn appends() { let mut s = String::from(\"rust\"); append_suffix(&mut s, \"ling\"); assert_eq!(s, \"rustling\"); }\n#[test]\nfn twice() { let mut s = String::new(); append_suffix(&mut s, \"å\"); append_suffix(&mut s, \"!\"); assert_eq!(s, \"å!\"); }\n#[test]\nfn empty_suffix() { let mut s = String::from(\"x\"); append_suffix(&mut s, \"\"); assert_eq!(s, \"x\"); }"
  }
]
