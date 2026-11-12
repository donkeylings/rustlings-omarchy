.pragma library
.import "Foundations.js" as Foundations

// A fixed local pool. The calendar date and selected level choose a stable
// puzzle; neither opening the panel nor restarting the shell changes it.
var levels = ["foundations", "beginner", "intermediate", "advanced", "pro"]

var puzzles = {
  foundations: Foundations.lessons,
  beginner: [
    {title:"Sum the evens", description:"Return the sum of all even integers in the slice. An empty slice sums to zero.", example:"sum_evens(&[1, 2, 3, 4]) → 6", hint:"Use iter(), filter(), then sum().", source:"pub fn sum_evens(values: &[i32]) -> i32 {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(sum_evens(&[1, 2, 3, 4]), 6); }\n#[test]\nfn empty() { assert_eq!(sum_evens(&[]), 0); }\n#[test]\nfn negatives() { assert_eq!(sum_evens(&[-4, -3, 2]), -2); }"},
    {title:"Reverse words", description:"Reverse the order of whitespace-separated words, joining them with one space.", example:"reverse_words(\"  rust is fun \" ) → \"fun is rust\"", hint:"split_whitespace() gives you an iterator; collect into a Vec and reverse it.", source:"pub fn reverse_words(input: &str) -> String {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(reverse_words(\"  rust is fun \"), \"fun is rust\"); }\n#[test]\nfn empty() { assert_eq!(reverse_words(\" \"), \"\"); }"},
    {title:"First duplicate", description:"Return the first value encountered for a second time, or None if every value is unique.", example:"first_duplicate(&[3, 1, 4, 1, 3]) → Some(1)", hint:"A HashSet records values already seen.", source:"pub fn first_duplicate(values: &[i32]) -> Option<i32> {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(first_duplicate(&[3, 1, 4, 1, 3]), Some(1)); }\n#[test]\nfn unique() { assert_eq!(first_duplicate(&[1, 2, 3]), None); }"}
  ],
  intermediate: [
    {title:"Balanced brackets", description:"Check whether (), [], and {} are correctly nested. Ignore all other characters.", example:"balanced(\"{a[(b)]}\") → true", hint:"Push opening brackets onto a stack; each closing bracket must match the top.", source:"pub fn balanced(input: &str) -> bool {\n    todo!()\n}\n", tests:"#[test]\nfn nested() { assert!(balanced(\"{a[(b)]}\")); }\n#[test]\nfn crossed() { assert!(!balanced(\"([)]\")); }\n#[test]\nfn unfinished() { assert!(!balanced(\"(()\")); }"},
    {title:"Group anagrams", description:"Group words with the same letters. Sort words within each group and sort groups by their first word. Input contains lowercase ASCII words.", example:"group_anagrams(&[\"eat\", \"tea\", \"cat\"]) → [[\"cat\"], [\"eat\", \"tea\"]]", hint:"Use sorted bytes as a HashMap key, then sort the output.", source:"pub fn group_anagrams(words: &[&str]) -> Vec<Vec<String>> {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(group_anagrams(&[\"eat\", \"tea\", \"cat\"]), vec![vec![\"cat\"], vec![\"eat\", \"tea\"]]); }\n#[test]\nfn empty() { assert!(group_anagrams(&[]).is_empty()); }"},
    {title:"Merge intervals", description:"Merge overlapping or touching inclusive intervals. Return intervals sorted by start. Each pair has start <= end.", example:"merge(&[(1, 3), (2, 6), (8, 10)]) → [(1, 6), (8, 10)]", hint:"Sort by start, then compare each interval with the last output interval.", source:"pub fn merge(intervals: &[(i32, i32)]) -> Vec<(i32, i32)> {\n    todo!()\n}\n", tests:"#[test]\nfn overlaps() { assert_eq!(merge(&[(8, 10), (1, 3), (2, 6)]), vec![(1, 6), (8, 10)]); }\n#[test]\nfn touching() { assert_eq!(merge(&[(1, 2), (2, 4)]), vec![(1, 4)]); }"}
  ],
  advanced: [
    {title:"Longest unique substring", description:"Return the length in Unicode scalar values of the longest substring without repeating characters.", example:"longest_unique(\"abcabcbb\") → 3", hint:"Use a sliding window and remember each char's latest position.", source:"pub fn longest_unique(input: &str) -> usize {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(longest_unique(\"abcabcbb\"), 3); }\n#[test]\nfn unicode() { assert_eq!(longest_unique(\"åßå\"), 2); }\n#[test]\nfn empty() { assert_eq!(longest_unique(\"\"), 0); }"},
    {title:"Coin change", description:"Find the fewest coins needed to make amount, or None if impossible. Coins are positive and reusable.", example:"min_coins(&[1, 3, 4], 6) → Some(2)", hint:"Dynamic programming: best[a] depends on best[a - coin].", source:"pub fn min_coins(coins: &[usize], amount: usize) -> Option<usize> {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(min_coins(&[1, 3, 4], 6), Some(2)); }\n#[test]\nfn impossible() { assert_eq!(min_coins(&[2], 3), None); }\n#[test]\nfn zero() { assert_eq!(min_coins(&[], 0), Some(0)); }"},
    {title:"Topological order", description:"Return a valid order for tasks 0..n given prerequisite edges (before, after), or None if there is a cycle. Choose the smallest available task at each step.", example:"topological(3, &[(0, 2), (1, 2)]) → Some([0, 1, 2])", hint:"Track indegrees and use a min-heap or ordered set for zero-indegree tasks.", source:"pub fn topological(n: usize, edges: &[(usize, usize)]) -> Option<Vec<usize>> {\n    todo!()\n}\n", tests:"#[test]\nfn order() { assert_eq!(topological(3, &[(0, 2), (1, 2)]), Some(vec![0, 1, 2])); }\n#[test]\nfn cycle() { assert_eq!(topological(2, &[(0, 1), (1, 0)]), None); }"}
  ],
  pro: [
    {title:"LRU cache", description:"Implement an LRU cache for i32 keys and values. get refreshes recency; put updates or inserts; when full, evict the least recently used key. Capacity is positive.", example:"put(1, 10); put(2, 20); get(1); put(3, 30) → get(2) is None", hint:"Correctness first: HashMap plus VecDeque is enough, even if operations are linear.", source:"pub struct LruCache {\n    // Add fields.\n}\nimpl LruCache {\n    pub fn new(capacity: usize) -> Self { todo!() }\n    pub fn get(&mut self, key: i32) -> Option<i32> { todo!() }\n    pub fn put(&mut self, key: i32, value: i32) { todo!() }\n}\n", tests:"#[test]\nfn eviction() { let mut c = LruCache::new(2); c.put(1, 10); c.put(2, 20); assert_eq!(c.get(1), Some(10)); c.put(3, 30); assert_eq!(c.get(2), None); }\n#[test]\nfn update() { let mut c = LruCache::new(1); c.put(1, 10); c.put(1, 11); assert_eq!(c.get(1), Some(11)); }"},
    {title:"Dijkstra shortest paths", description:"For a directed graph with nonnegative weights, return shortest distances from start. Unreachable nodes are None. Nodes are 0..n.", example:"shortest_paths(3, &[(0,1,4),(0,2,1),(2,1,2)], 0) → [Some(0), Some(3), Some(1)]", hint:"Use BinaryHeap with Reverse and skip stale queue entries.", source:"pub fn shortest_paths(n: usize, edges: &[(usize, usize, u64)], start: usize) -> Vec<Option<u64>> {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(shortest_paths(3, &[(0,1,4),(0,2,1),(2,1,2)], 0), vec![Some(0), Some(3), Some(1)]); }\n#[test]\nfn unreachable() { assert_eq!(shortest_paths(2, &[], 0), vec![Some(0), None]); }"},
    {title:"Edit distance", description:"Return the minimum insertions, deletions, and substitutions to turn one Unicode string into another. Count Unicode scalar values, not bytes.", example:"edit_distance(\"kitten\", \"sitting\") → 3", hint:"Use dynamic programming over Vec<char>; each cell depends on three neighbors.", source:"pub fn edit_distance(a: &str, b: &str) -> usize {\n    todo!()\n}\n", tests:"#[test]\nfn sample() { assert_eq!(edit_distance(\"kitten\", \"sitting\"), 3); }\n#[test]\nfn unicode() { assert_eq!(edit_distance(\"å\", \"a\"), 1); }\n#[test]\nfn empty() { assert_eq!(edit_distance(\"\", \"abc\"), 3); }"}
  ]
}

function puzzleFor(date, level) {
  var chosen = puzzles[level] ? level : "beginner"
  var day = Math.floor(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / 86400000)
  return puzzles[chosen][((day % puzzles[chosen].length) + puzzles[chosen].length) % puzzles[chosen].length]
}

function dateKey(date) {
  return date.getFullYear() + "-" + ("0" + (date.getMonth() + 1)).slice(-2) + "-" + ("0" + date.getDate()).slice(-2)
}
