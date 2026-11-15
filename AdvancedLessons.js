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
