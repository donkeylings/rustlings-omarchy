.pragma library

var traits = [
  {
    id: "advanced-article-summary", topic: "Traits", difficulty: "advanced",
    prerequisites: ["intermediate-parse-age"],
    goal: "Implement a trait method for a concrete struct.",
    title: "Summarize an article",
    description: "Implement Summary for Article. The summary must contain its title, then a space, an em dash, another space, and its author.",
    example: "Article { title: \"Rust\", author: \"Ada\" }.summary() → \"Rust — Ada\"",
    hint: "Use format!(\"{} — {}\", self.title, self.author) inside the trait implementation.",
    source: "pub trait Summary {\n    fn summary(&self) -> String;\n}\n\npub struct Article {\n    pub title: String,\n    pub author: String,\n}\n\nimpl Summary for Article {\n    fn summary(&self) -> String {\n        // TODO: format the article fields.\n        todo!()\n    }\n}\n",
    tests: "#[test]\nfn summary() { let article = Article { title: String::from(\"Rust\"), author: String::from(\"Ada\") }; assert_eq!(article.summary(), \"Rust — Ada\"); }\n#[test]\nfn empty_title() { let article = Article { title: String::new(), author: String::from(\"Lin\") }; assert_eq!(article.summary(), \" — Lin\"); }"
  }
]

var concurrency = [
  {
    id: "pro-scoped-parallel-sum", topic: "Scoped threads", difficulty: "pro",
    prerequisites: ["advanced-article-summary", "intermediate-checked-sum"],
    goal: "Use scoped threads to borrow two halves of a slice and combine their results.",
    title: "Parallel sum",
    description: "Sum a slice of i64 values by running one worker for each half with scoped threads. Return zero for an empty slice. Test inputs fit in i64.",
    example: "parallel_sum(&[1, 2, 3, 4]) → 10",
    hint: "Split at values.len() / 2. Each scoped worker can borrow one half and use iter().sum::<i64>(); join both handles and add their results.",
    source: "pub fn parallel_sum(values: &[i64]) -> i64 {\n    let (first, second) = values.split_at(values.len() / 2);\n    std::thread::scope(|scope| {\n        let left = scope.spawn(|| -> i64 { todo!() });\n        let right = scope.spawn(|| -> i64 { todo!() });\n        left.join().unwrap() + right.join().unwrap()\n    })\n}\n",
    tests: "#[test]\nfn even() { assert_eq!(parallel_sum(&[1, 2, 3, 4]), 10); }\n#[test]\nfn odd_and_negative() { assert_eq!(parallel_sum(&[-3, 8, 2]), 7); }\n#[test]\nfn empty() { assert_eq!(parallel_sum(&[]), 0); }"
  }
]

var generics = [
  {
    id: "advanced-normalize-all", topic: "Generic traits and iterators", difficulty: "advanced",
    prerequisites: ["advanced-article-summary", "beginner-reverse-words"],
    goal: "Combine an AsRef<str> trait bound with iterator adapters.",
    title: "Normalize every label",
    description: "Accept a slice of string-like values. Trim surrounding whitespace and lowercase each value, preserving order and empty strings. Work with both &str and String inputs.",
    example: "normalize_all(&[\" Rust \", \"Å\"]) → [\"rust\", \"å\"]",
    hint: "Use items.iter().map(...).collect(). Inside map, call as_ref(), trim(), and to_lowercase().",
    source: "pub fn normalize_all<T: AsRef<str>>(items: &[T]) -> Vec<String> {\n    // TODO: transform each borrowed value without changing the input.\n    todo!()\n}\n",
    tests: "#[test]\nfn string_slices() { assert_eq!(normalize_all(&[\" Rust \", \"Å\"]), vec![\"rust\", \"å\"]); }\n#[test]\nfn owned_strings() { let items = vec![String::from(\" Hi \"), String::new()]; assert_eq!(normalize_all(&items), vec![\"hi\", \"\"]); assert_eq!(items[0], \" Hi \" ); }\n#[test]\nfn empty() { let items: Vec<String> = vec![]; assert!(normalize_all(&items).is_empty()); }"
  }
]

var algorithms = [
  {
    id: "pro-top-k-frequent", topic: "Hash maps and ranking", difficulty: "pro",
    prerequisites: ["intermediate-group-anagrams", "advanced-normalize-all"],
    goal: "Count values and apply a deterministic ordering to the results.",
    title: "Top K frequent values",
    description: "Return up to k distinct values ordered by frequency descending. Break frequency ties by numeric value ascending. Return an empty vector when k is zero or the input is empty.",
    example: "top_k(&[4, 4, 1, 1, 3], 2) → [1, 4]",
    hint: "Count into a HashMap, collect (value, count) pairs, sort by count descending then value ascending, and take k values.",
    source: "pub fn top_k(values: &[i32], k: usize) -> Vec<i32> {\n    // TODO: count frequencies and rank with a stable tie rule.\n    todo!()\n}\n",
    tests: "#[test]\nfn ties() { assert_eq!(top_k(&[4, 4, 1, 1, 3], 2), vec![1, 4]); }\n#[test]\nfn more_than_distinct() { assert_eq!(top_k(&[3, 3, 2, 2, 1], 5), vec![2, 3, 1]); }\n#[test]\nfn empty_or_zero() { assert!(top_k(&[], 3).is_empty()); assert!(top_k(&[1, 1], 0).is_empty()); }\n#[test]\nfn negatives() { assert_eq!(top_k(&[-2, 1, -2, 1], 2), vec![-2, 1]); }"
  }
]
