.pragma library

// Zero-level exercises used by the date-based Foundations daily puzzle pool.
var lessons = [
  {
    id: "return-forty-two",
    title: "Return your first value",
    description: "Make answer() return the integer 42. Replace the placeholder number, then run the tests.",
    theory: "A function is a named piece of code. fn introduces a function, and pub makes it available outside its module. The empty () means there are no inputs. -> i32 says the output is a signed 32-bit integer (a whole number that can be negative). Inside the braces, the final expression without a semicolon is the returned value. A semicolon would discard that value. You only need to edit the function body; the test runner calls it for you.",
    example: "answer() → 42",
    hint: "Replace 0 with 42. Leave the final number without a semicolon.",
    source: "pub fn answer() -> i32 {\n    // TODO: return the number 42 instead of this placeholder.\n    0\n}\n",
    tests: "#[test]\nfn returns_forty_two() { assert_eq!(answer(), 42); }\n",
    solution: "pub fn answer() -> i32 {\n    42\n}\n"
  },
  {
    id: "let-binding",
    title: "Give a value a name",
    description: "Set the local binding number to 7 and return it from lucky_number().",
    theory: "let gives a value a name, called a binding: let number = 7;. The semicolon ends this statement. Later expressions can use number instead of writing 7 again. Bindings cannot be reassigned by default. Rust can infer this binding's integer type from the i32 return type. Keep number as the final expression to return its value.",
    example: "lucky_number() → 7",
    hint: "Change the value after = in the let statement to 7; keep the final number expression.",
    source: "pub fn lucky_number() -> i32 {\n    // TODO: bind the value 7 to number.\n    let number = 0;\n    number\n}\n",
    tests: "#[test]\nfn returns_bound_value() { assert_eq!(lucky_number(), 7); }\n",
    solution: "pub fn lucky_number() -> i32 {\n    let number = 7;\n    number\n}\n"
  },
  {
    id: "add-parameters",
    title: "Accept two inputs",
    description: "Return the sum of the two i32 inputs a and b. Inputs and their sum fit in i32.",
    theory: "Parameters are named inputs listed inside a function's parentheses. a: i32 means the caller supplies an integer named a; a comma separates it from b: i32. Each call can supply different values. The + operator adds numbers. Use a + b as the final expression so the answer depends on both inputs.",
    example: "add(3, 4) → 7; add(-2, 5) → 3",
    hint: "Replace the placeholder expression with a + b (without a semicolon).",
    source: "pub fn add(a: i32, b: i32) -> i32 {\n    // TODO: add both parameters instead of returning only a.\n    a\n}\n",
    tests: "#[test]\nfn two_inputs() { assert_eq!(add(3, 4), 7); assert_eq!(add(4, 3), 7); }\n#[test]\nfn zero_and_negatives() { assert_eq!(add(0, 0), 0); assert_eq!(add(-2, 5), 3); assert_eq!(add(-4, -3), -7); }\n",
    solution: "pub fn add(a: i32, b: i32) -> i32 {\n    a + b\n}\n"
  },
  {
    id: "mutable-increment",
    title: "Change a local value",
    description: "Use a mutable local binding to return n increased by one. n is smaller than the largest i32 value.",
    theory: "let mut allows a binding to change after it is created. let mut value = n; starts value at the input n. The statement value = value + 1; computes a new value and assigns it back. Unlike the final return expression, an assignment statement ends with a semicolon. Updating this local copy does not change anything in the caller.",
    example: "increment(4) → 5; increment(-1) → 0",
    hint: "Add mut after let, then add value = value + 1; before the final value expression.",
    source: "pub fn increment(n: i32) -> i32 {\n    // TODO: make value mutable and increase it by one.\n    let value = n;\n    value\n}\n",
    tests: "#[test]\nfn increases_by_one() { assert_eq!(increment(4), 5); assert_eq!(increment(0), 1); }\n#[test]\nfn negative_input() { assert_eq!(increment(-1), 0); assert_eq!(increment(-10), -9); }\n",
    solution: "pub fn increment(n: i32) -> i32 {\n    let mut value = n;\n    value = value + 1;\n    value\n}\n"
  },
  {
    id: "boolean-positive",
    title: "Return true or false",
    description: "Return true when n is strictly greater than zero, and false for zero or a negative number.",
    theory: "bool is Rust's Boolean type: its only values are true and false. A comparison such as n > 0 produces a bool directly. The > operator means strictly greater than; >= would also include equality. A comparison can be the final expression, just like a number.",
    example: "is_positive(3) → true; is_positive(0) → false",
    hint: "Return the comparison n > 0 rather than the fixed value false.",
    source: "pub fn is_positive(n: i32) -> bool {\n    // TODO: compare n with zero.\n    false\n}\n",
    tests: "#[test]\nfn positive() { assert!(is_positive(1)); assert!(is_positive(42)); }\n#[test]\nfn not_positive() { assert!(!is_positive(0)); assert!(!is_positive(-1)); assert!(!is_positive(-42)); }\n",
    solution: "pub fn is_positive(n: i32) -> bool {\n    n > 0\n}\n"
  },
  {
    id: "if-maximum",
    title: "Choose with if",
    description: "Return the larger of a and b. Equal inputs return that same value.",
    theory: "if checks a bool condition. When it is true, the first block runs; otherwise the else block runs. Rust does not require parentheses around the condition. An if/else can itself be an expression: each branch ends in a value of the same type. Here both branches should produce an i32, and the whole if/else is the function's final expression.",
    example: "maximum(2, 9) → 9; maximum(5, 5) → 5",
    hint: "Use if a > b { a } else { b } as the final expression.",
    source: "pub fn maximum(a: i32, b: i32) -> i32 {\n    // TODO: choose a or b with an if/else expression.\n    a\n}\n",
    tests: "#[test]\nfn either_input_can_win() { assert_eq!(maximum(2, 9), 9); assert_eq!(maximum(9, 2), 9); }\n#[test]\nfn equal_and_negative() { assert_eq!(maximum(5, 5), 5); assert_eq!(maximum(-8, -3), -3); assert_eq!(maximum(-3, -8), -3); }\n",
    solution: "pub fn maximum(a: i32, b: i32) -> i32 {\n    if a > b {\n        a\n    } else {\n        b\n    }\n}\n"
  },
  {
    id: "static-greeting",
    title: "Return a short text",
    description: "Return exactly the text Hello, Rust! with the same capitalization, comma, space, and exclamation mark.",
    theory: "Text in double quotes is a string literal, for example \"Hello!\". The type &'static str describes a reference (&) to string text (str) that stays available for the whole program ('static). A literal is stored with the program, so it can be returned with this type. You do not need to allocate or change text in this lesson; return the quoted literal as the final expression.",
    example: "greeting() → \"Hello, Rust!\"",
    hint: "Replace the empty string \"\" with \"Hello, Rust!\". Keep the quotes.",
    source: "pub fn greeting() -> &'static str {\n    // TODO: return the exact greeting as a string literal.\n    \"\"\n}\n",
    tests: "#[test]\nfn exact_greeting() { assert_eq!(greeting(), \"Hello, Rust!\"); }\n",
    solution: "pub fn greeting() -> &'static str {\n    \"Hello, Rust!\"\n}\n"
  },
  {
    id: "for-range-sum",
    title: "Repeat with a for loop",
    description: "Return the sum of every integer from 1 through n, including n. n is a u32 between 0 and 100 inclusive. For n = 0, return 0.",
    theory: "u32 is an unsigned 32-bit integer: it represents whole numbers starting at zero. A for loop repeats its block for each value in a range. In for number in 1..=n, the range includes both endpoints. For n = 0 this range has no values, so the loop does not run. Start a mutable total at zero, add each number to it inside the loop, then return total after the loop. The bound n <= 100 keeps the sum small.",
    example: "sum_to(4) → 10; sum_to(0) → 0",
    hint: "Make total mutable. Before returning it, use for number in 1..=n { total = total + number; }.",
    source: "pub fn sum_to(n: u32) -> u32 {\n    // TODO: make total mutable and add each number in 1..=n.\n    let total = 0;\n    total\n}\n",
    tests: "#[test]\nfn empty_and_one() { assert_eq!(sum_to(0), 0); assert_eq!(sum_to(1), 1); }\n#[test]\nfn inclusive_sum() { assert_eq!(sum_to(4), 10); assert_eq!(sum_to(5), 15); }\n#[test]\nfn upper_bound() { assert_eq!(sum_to(100), 5050); }\n",
    solution: "pub fn sum_to(n: u32) -> u32 {\n    let mut total = 0;\n    for number in 1..=n {\n        total = total + number;\n    }\n    total\n}\n"
  },
  {
    id: "array-first",
    title: "Read from an array",
    description: "Return the first value in an array containing exactly three i32 integers.",
    theory: "An array stores a fixed number of values of the same type. [i32; 3] means an array of three i32 values; [8, 4, 2] creates one. Square brackets also select a value by its index. Rust indices start at zero: values[0] is first, values[1] is second, and values[2] is third. An index outside these positions would panic, so use index 0 here.",
    example: "first([8, 4, 2]) → 8",
    hint: "Replace the fixed number with values[0].",
    source: "pub fn first(values: [i32; 3]) -> i32 {\n    // TODO: read the array element at index zero.\n    0\n}\n",
    tests: "#[test]\nfn reads_first_not_other_positions() { assert_eq!(first([8, 4, 2]), 8); assert_eq!(first([2, 8, 4]), 2); }\n#[test]\nfn zero_and_negative() { assert_eq!(first([0, 9, 7]), 0); assert_eq!(first([-5, 0, 3]), -5); }\n",
    solution: "pub fn first(values: [i32; 3]) -> i32 {\n    values[0]\n}\n"
  },
  {
    id: "double-positive",
    title: "Put the basics together",
    description: "Return twice n when n is positive; otherwise return zero. Inputs are between -100 and 100 inclusive, so doubling fits in i32.",
    theory: "Combine a parameter, a comparison, arithmetic, and an if/else expression. First check whether n > 0. In that branch, use n + n to double the input; the other branch produces 0. Both branches return i32 values. Keep the if/else as the final expression, and do not add a semicolon after either branch's result. The function takes one i32 whole-number input and returns an i32; n + n adds the input to itself.",
    example: "double_positive(6) → 12; double_positive(-3) → 0",
    hint: "Use if n > 0 { n + n } else { 0 }.",
    source: "pub fn double_positive(n: i32) -> i32 {\n    // TODO: double positive inputs with if/else; otherwise return zero.\n    0\n}\n",
    tests: "#[test]\nfn doubles_positive() { assert_eq!(double_positive(1), 2); assert_eq!(double_positive(6), 12); assert_eq!(double_positive(100), 200); }\n#[test]\nfn zero_otherwise() { assert_eq!(double_positive(0), 0); assert_eq!(double_positive(-3), 0); assert_eq!(double_positive(-100), 0); }\n",
    solution: "pub fn double_positive(n: i32) -> i32 {\n    if n > 0 {\n        n + n\n    } else {\n        0\n    }\n}\n"
  }
]
