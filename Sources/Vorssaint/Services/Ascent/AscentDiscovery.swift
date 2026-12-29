// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import Foundation

struct AscentReflection: Codable {
    var challenge = ""
    var discovery = ""
    var checks = Set<String>()
}

struct AscentBrief {
    let day: AscentDailySession
    let slot: Int
    var task: AscentTask { day.subtasks[slot] }
    var week: Int { day.dayIndex / 7 + 1 }
    var role: String { ["Learn", "Practice", "Project brief", "Self-assessment"][slot] }
    var phase: String {
        switch week {
        case 1...4: return "Foundation"
        case 5...10: return "Development"
        case 11...16: return "Application"
        case 17...24: return "AI engineering"
        case 25...28: return "Advanced engineering"
        default: return "Independent delivery"
        }
    }
    var projectIndex: Int? {
        [1...4, 5...7, 11...14, 17...17, 19...20, 21...28, 29...31].firstIndex { $0.contains(week) }
    }
    var title: String {
        if slot == 1, let challenge = blindChallenge { return challenge }
        if slot == 0 && task.title.hasPrefix("Read the example") { return "Explore: " + day.title }
        return task.title
    }
    var objective: String {
        if day.dayIndex == 0 {
            return [
                "Collect monthly income and expenses from a person. Explain the difference between the text they type and the numbers you need for calculations.",
                "You earn €1,000 a month. Rent is €490, insurance €145 and groceries €120. Calculate expenditure, balance, rent share, daily allowance for a 30-day month and annual savings.",
                "Build a command-line budget calculator for a student living independently. Ask for income, rent, insurance and groceries. Report total expenses, balance, rent share, daily allowance and annual savings.",
                "Audit the calculator without looking at its source. Predict the results for a balanced budget, overspending and zero income. Compare your predictions with the program and explain any differences.",
            ][slot]
        }
        if let guide = foundation { return guide.tasks[slot] }
        let exercise = blindChallenge ?? day.exercise ?? day.title
        let assessment = day.assessment ?? day.title
        switch slot {
        case 0: return "Research “\(day.title)”. Find the idea you would need to tackle this problem: \(exercise)"
        case 1: return exercise
        case 2: return blindChallenge ?? day.assignment ?? exercise
        default: return assessment
        }
    }
    var practice: String {
        if day.dayIndex == 0 && slot == 0 {
            return
                "Create a Python program that asks for income and rent, then displays both with labels. Try a whole number and a decimal. Explain the type of each value before and after conversion."
        }
        if slot == 0 {
            return blindChallenge ?? day.exercise ?? day.title
        }
        if slot == 3 {
            return "\(objective) Use evidence from your attempt at “\(day.title)” to justify your answer."
        }
        return objective
    }
    var questions: [String] {
        if day.dayIndex == 0 {
            return [
                [
                    "What does assignment store?", "Why does input() return text?",
                    "When would int lose information that float keeps?",
                    "How will you display the values with print()?",
                ],
                [
                    "Which quantities are monthly and which are annual?",
                    "What does 100% represent in your rent calculation?", "When should you round the result?",
                ],
                [
                    "Which inputs must be positive?", "What should a negative balance communicate?",
                    "How would a student know which unit each result uses?",
                ],
                [
                    "Can you explain each line without reading your notes?",
                    "Which calculation is undefined at zero income?", "What would change for weekly expenses?",
                ],
            ][slot]
        }
        if let guide = foundation { return [guide.question, guide.check] }
        let check = day.assessment ?? day.title
        if week > 24 { return [check] }
        if week > 10 { return [check, context.question] }
        return [context.question, check, "What would change if you chose a different input for “\(day.title)”?"]
    }
    var criteria: [String] {
        if day.dayIndex == 0 {
            return [
                [
                    "I can collect and display two different sets of values.",
                    "I can explain a variable’s name, value and type.",
                    "I can handle a decimal amount without dropping the cents.",
                ],
                [
                    "I used inputs rather than hardcoded results.", "I verified all five calculations independently.",
                    "I tried a second budget with decimal expenses.",
                ],
                [
                    "My budget.py runs from a terminal.", "A README explains how to run it and includes sample output.",
                    "All five results have clear labels and units.", "I documented how zero income affects the result.",
                ],
                [
                    "I compared predictions with actual output.", "I explained a discrepancy or limitation.",
                    "I can rebuild the calculation without my notes.",
                ],
            ][slot]
        }
        if let guide = foundation {
            return [
                guide.evidence,
                [
                    "I can explain the concept without my notes.", "I checked my prediction against a second input.",
                    "I can demonstrate the change in my budget project.", "I documented the failing or boundary case.",
                ][slot],
            ]
        }
        let evidence = [
            "Explain \(day.title.lowercased()) in your own words and cite the relevant source section.",
            "Record your prediction and the observed result for the exercise.",
            context.delivery,
            "Answer the assessment without notes and identify a limitation.",
        ][slot]
        return [
            evidence,
            week >= 25
                ? "Defend one tradeoff with evidence from your work." : "Verify a second case of your own choosing.",
        ]
    }
    var hints: [String] {
        if day.dayIndex == 0 {
            return [
                [
                    "What distinguishes the text ‘10’ from the number 10?",
                    "Look for input and type conversion in CS50P Lecture 0.",
                ],
                [
                    "What fraction of your total income goes toward rent?",
                    "How is a fraction related to a percentage?",
                    "Review division in the Numbers section of the Python tutorial.",
                ],
                [
                    "Which results depend on the same monthly quantity?",
                    "Separate the values a user supplies from the values you derive.",
                ],
                ["What happens when expenses exactly match income?", "Which output depends on dividing by income?"],
            ][slot]
        }
        if let guide = foundation { return day.dayIndex == 6 ? [] : [guide.question] }
        if week > 24 { return [] }
        if week > 10 { return [context.question] }
        return [
            context.question,
            "Look up “\(keywords)” in the recommended material. Which assumption does its example make?",
        ]
    }
    var expected: String? {
        if day.dayIndex == 0 {
            return slot == 0
                ? nil
                : "For €1,000 income and €490, €145 and €120 expenses: €755 spent, €245 left, 49% rent share, €8.17 per day over 30 days and €2,940 per year."
        }
        if let guide = foundation { return slot == 0 ? nil : guide.result }
        if slot == 0 { return nil }
        if blindChallenge != nil { return day.exercise }
        return day.example
    }
    private var blindChallenge: String? {
        switch day.dayIndex {
        case 57: return "For 2, 4 and 6, calculate both population and sample variance."
        case 85: return "Calculate precision and recall from yesterday’s confusion matrix."
        default: return nil
        }
    }
    var resultLabel: String {
        week == 1 || blindChallenge != nil ? "Check expected results" : "Compare with a related example"
    }
    var sourceFocus: String {
        if day.dayIndex == 0 {
            return [
                "Lecture 0 · Variables, input, strings, integers and floats",
                "Python tutorial · 3.1.1 Numbers: arithmetic, division and precedence",
                "Lecture 0 · Calculator, user input and displaying results",
                "Lecture 0 notes · Types, rounding and formatting output",
            ][slot]
        }
        return "\(context.topic) · Look for: \(keywords)"
    }
    // Search terms, not claims about section names in changing third-party editions.
    private var keywords: String { String(Self.terms[week - 1][day.dayIndex % 7]) }
    private static let terms = """
        input and float|conditionals and ValueError|for loops and accumulators|strip and casefold|sum and integer cents|dictionary keys and grouping|functions and return values
        slice bounds and negative indices|sets and uniqueness|sorted and key functions|parameters and return values|mutable default arguments|nested dictionaries and averages|membership tests and iteration
        venv and interpreter paths|DictReader and JSON decoding|exception handling and row numbers|instance attributes and constructors|type annotations and logging levels|module imports and __main__|test cases and assertions
        reshape and axis|read_csv and dtypes|drop_duplicates and to_datetime|merge and join cardinality|groupby and aggregation|line_chart and time series|to_csv and index
        composite primary keys|COPY and foreign keys|JOIN ON and aliases|GROUP BY and SUM|WITH and common table expressions|RANK and PARTITION BY|index scans and EXPLAIN
        pipelines and redirection|branches and staging|conflict markers and merge commits|revert and history|environment variables and ignored files|fixtures and parametrization|diff and code review
        HTTP status and response body|pagination and query parameters|timeouts and retry limits|request models and validation|ON CONFLICT and uniqueness|path operations and response models|mock responses and failure cases
        logarithms and exponential growth|Euclidean norm|row by column products|matmul and array shape|dot product and magnitude|linear dependence and rank|eigenvalues and invariant directions
        outliers and robust estimators|variance and pvariance|random seed and relative frequency|conditional probability and base rates|distribution shape and spread|standard error and confidence level|correlation and null hypothesis
        squared error and minima|power rule and slope|composition and chain rule|partial derivatives and gradients|learning rate and parameter updates|least squares and residuals|convergence and overshooting
        prediction horizon and target|missing readings and units|train_test_split and preprocessing|SimpleImputer and median|OneHotEncoder and StandardScaler|Pipeline and DummyClassifier|data leakage and fit_transform
        logistic function and saturation|LogisticRegression and predict_proba|n_neighbors and distance|split criteria and tree depth|bagging and feature sampling|boosting and residuals|principal components and cluster centres
        confusion matrix and class order|precision and recall denominators|thresholds and class imbalance|MAE and RMSE|cross-validation folds|decision threshold and validation set|misclassification cost and sensitivity
        ColumnTransformer and Pipeline|run parameters and metrics|permutation importance|model persistence and version compatibility|input schema and field constraints|POST and response models|test set and generalisation
        weights and bias|ReLU and sigmoid|matrix shapes and activations|log probabilities and class targets|local derivatives and gradient flow|moment estimates and step size|training mode and dropout probability
        tensor shapes and dtype|requires_grad and backward|batch_size and shuffle|Linear and forward|zero_grad and optimizer step|eval and state_dict|load_state_dict and inference mode
        token boundaries and punctuation|ngram_range and inverse document frequency|text classification pipeline|multilingual semantic similarity|queries keys and values|sequence classification and tokenizers|per-language confusion matrix
        causal language modelling|subword tokenization|context window and truncation|temperature and top-p|token counts and inference time|local model tags and generation|grounding and unsupported claims
        BaseModel and optional fields|chat request and response|required and preferred qualifications|JSON schema validation|few-shot examples|evidence spans and attribution|missing fields and unknown values
        prompt templates and versioning|truncation and token budgets|streaming chunks|timeout and error responses|model comparison and evaluation set|cache keys and response time|retrieval versus fine-tuning
        document metadata and provenance|encode and embedding dimensions|cosine similarity and distance|HNSW and vector operators|metadata filters|full-text search and exact terms|top-k and precision
        page index and text extraction|chunk overlap and boundaries|document IDs and embeddings|retriever and similarity search|source metadata and attribution|abstention and relevance thresholds|cross-language retrieval
        full-text ranking and vector search|cross-encoder reranking|query expansion and context|source authority and version dates|upsert and stale records|row-level security policies|recall at k and ranking quality
        tool descriptions and argument schemas|structured lookup results|credit totals and duplicate modules|message history and state|recursion limit and stop conditions|tool errors and fallback|deterministic chains and agents
        state graphs and edges|state schema and reducers|conditional edges|checkpointers and thread IDs|interrupt and resume|constraints and graph routing|durable execution and replay
        hosts clients and servers|stdio transport and initialization|tool registration and read-only access|list_tools and call_tool|inputSchema and validation|structured logging and errors|tool lifecycle and permissions
        fixtures and reference answers|multi-context evaluation|clarification criteria|unanswerable queries and abstention|multilingual test parametrization|access-control fixtures|context recall and faithfulness
        sensitive information disclosure|response validation|row-level security and roles|untrusted document boundaries|rate limits and timeouts|audit records and approval|regression fixtures and parametrization
        build context and .dockerignore|image tags and layers|services and networks|named volumes|readiness and status codes|retriever integration|container lifecycle and persistence
        hourly rates and transfer fees|IAM least privilege|S3 objects and lifecycle|private subnets and security groups|budget thresholds|deployment rehearsal and health checks|resource inventory and billing
        workflow triggers and jobs|artifact registry and versions|trace spans and attributes|latency percentiles and usage|input distributions and drift|model aliases and rollback|evaluation runs and evidence
        repository README and setup|flowcharts and labelled edges|demo scenario and recovery|measured outcomes and scope|collections and complexity|retrieval latency and quality|portfolio evidence and role requirements
        """.split(separator: "\n").map { $0.split(separator: "|") }
    var sources: [AscentMaterial] {
        if let guide = foundation {
            return [AscentMaterial(kind: "Read", title: guide.name, url: "https://docs.python.org/3/" + guide.path)]
        }
        let preferred = day.dayIndex == 0 ? ["Watch", "Reference", "Read", "Read"][slot] : "Read"
        return day.materials.filter { $0.kind == preferred }
    }
    private struct FoundationGuide {
        let name, path: String
        let tasks: [String]
        let question, check, evidence, result: String
    }
    private var foundation: FoundationGuide? {
        guard (1...6).contains(day.dayIndex) else { return nil }
        return Self.firstWeek[day.dayIndex - 1]
    }
    private static let firstWeek = [
        FoundationGuide(
            name: "Python · Handling exceptions", path: "tutorial/errors.html#handling-exceptions",
            tasks: [
                "Distinguish an unreadable amount from a valid number outside the allowed range.",
                "Decide which of ‘free’, −20, 0 and 15.50 are valid rent entries. Test your rules.",
                "Add validation to the budget calculator. Reject a negative bill and nonnumeric text without changing the balance.",
                "Defend your zero-rent policy. Demonstrate a valid entry immediately after a rejected one.",
            ],
            question: "Can every input be compared with zero?",
            check: "What information should the user get after a rejection?",
            evidence: "Invalid entries leave the ledger unchanged.",
            result: "‘free’ and −20 are rejected; 15.50 is accepted. Zero depends on your stated policy."),
        FoundationGuide(
            name: "Python · For statements", path: "tutorial/controlflow.html#for-statements",
            tasks: [
                "Explain how a running balance differs from the final total.",
                "Predict each balance starting from zero with +100, −30 and −20. Test a different order.",
                "Add a transaction history that reports the balance after every entry and handles an empty month.",
                "Explain which outputs change when the same transactions arrive in reverse order.",
            ],
            question: "Which value must survive from one transaction to the next?",
            check: "How many balances should three transactions produce?",
            evidence: "Each transaction contributes exactly once.",
            result: "The balances are 100, 70 and 50. Reversing the order changes the intermediate balances."),
        FoundationGuide(
            name: "Python · String stripping and case folding", path: "library/stdtypes.html#str.strip",
            tasks: [
                "Distinguish display text from a merchant key used for comparison.",
                "Compare ‘ REWE  ’, ‘rewe’ and ‘Rewe City’. Decide which names should match.",
                "Group expenses by normalised merchant while retaining the printed receipt labels.",
                "Demonstrate a pair of different merchants that an overly aggressive cleanup could merge.",
            ],
            question: "Which spaces carry meaning?", check: "Does cleaning an already clean key change it?",
            evidence: "Original receipt labels remain recoverable.",
            result: "The first two entries share a key. Rewe City remains distinct."),
        FoundationGuide(
            name: "Python · Summing an iterable", path: "library/functions.html#sum",
            tasks: [
                "Explain the difference between integer cents and a displayed euro amount.",
                "Predict the total of 199, 250 and 51 cents. Compare an empty list with a list containing zero.",
                "Produce a monthly total from a list of costs and display it in euros to two decimal places.",
                "Explain why the unit used for storage matters when adding many small expenses.",
            ],
            question: "At what point should cents become euros?",
            check: "Can a missing month be distinguished from a free purchase?",
            evidence: "The displayed amount agrees with the exact total in cents.",
            result: "500 cents is €5.00. Both empty and zero-only lists total zero."),
        FoundationGuide(
            name: "Python · Dictionaries", path: "tutorial/datastructures.html#dictionaries",
            tasks: [
                "Identify the key and the accumulated value in a category summary.",
                "Predict the category totals for bus 3, food 8 and bus 4. Try a new category.",
                "Add category totals to your monthly summary. Reconcile them against the original expenses.",
                "Prove that repeating a category retains its earlier expenses and that order does not change the totals.",
            ],
            question: "What distinguishes a new category from another payment in an existing one?",
            check: "Would replacing a value preserve the earlier expense?",
            evidence: "The category totals reconcile with the full ledger.",
            result: "Bus totals 7 and food totals 8. Together they account for 15."),
        FoundationGuide(
            name: "Python · Defining functions", path: "tutorial/controlflow.html#defining-functions",
            tasks: [
                "Recall the responsibilities of your budget calculator from memory. Consult the reference only after your attempt.",
                "Design test inputs for a month with no expenses and a month with expenses above income.",
                "Rebuild the calculator from a blank file without consulting earlier code. Include validation and a category summary.",
                "Demonstrate an empty month and a deficit. Explain how you would adapt the program to weekly income.",
            ],
            question: "Which assumptions did you make about income and expenses?",
            check: "Which case exposed the most fragile assumption?",
            evidence: "I can demonstrate both cases without my original code.",
            result: "An empty expense list leaves income unchanged. A deficit produces a negative balance."),
    ]
    private var context: (topic: String, question: String, delivery: String) {
        Self.contexts[week - 1]
    }
    private static let contexts: [(String, String, String)] = [
        (
            "Python values and control flow", "What type crosses each input boundary?",
            "Provide a runnable Python file and a sample terminal session."
        ),
        (
            "Collections and functions", "Does changing the collection affect its caller?",
            "Show a function contract and tests for empty and repeated values."
        ),
        (
            "Reproducible Python projects", "What would fail on another machine?",
            "Record dependencies and a clean run of the project."
        ),
        (
            "Arrays and tabular data", "What does each row represent before and after the operation?",
            "Reconcile the report totals against the source rows."
        ),
        (
            "PostgreSQL and race results", "Which columns uniquely identify one result?",
            "Include the schema or query and a duplicate check."
        ),
        (
            "Shell, Git and review", "What needs to be reversible?",
            "Save a reviewable diff or command transcript with an explanation."
        ),
        (
            "HTTP and FastAPI", "How does a missing result differ from a failed request?",
            "Document a successful request and a failure response."
        ),
        (
            "Vectors and transformations", "Which dimensions or directions must agree?",
            "Check your hand calculation against a plot or numerical result."
        ),
        (
            "Sampling and uncertainty", "What population does the sample represent?",
            "Report the statistic with its assumptions and interpretation."
        ),
        (
            "Derivatives and optimisation", "How does a small change affect the loss?",
            "Compare a prediction with a numerical check."
        ),
        (
            "Failure prediction", "Which information is available at prediction time?",
            "Document what the model can see and rule out leakage."
        ),
        (
            "Model behaviour", "Which change in the data would alter the decision?",
            "Compare predictions against a baseline on identical inputs."
        ),
        (
            "Validation and metrics", "Which error costs more in this setting?",
            "Include the evaluation split, metric and failure analysis."
        ),
        (
            "Model delivery", "Can another process reproduce your prediction?",
            "Provide a reproducible prediction and input contract."
        ),
        (
            "Neural networks", "Which quantities change during training?",
            "Trace a numerical example and verify its assumptions."
        ),
        ("PyTorch training", "Where should gradients accumulate?", "Record shapes and a repeatable validation result."),
        ("Bilingual classification", "Which language cues are lost?", "Compare the same intent in English and German."),
        (
            "Language model behaviour", "Which claim is supported by the input?",
            "Record the model settings, output and a limitation."
        ),
        (
            "Job description extraction", "How do you distinguish required skills from preferences?",
            "Tie extracted claims to evidence in the posting."
        ),
        (
            "LLM reliability", "Which variable changed between trials?",
            "Compare quality, latency and cost with one controlled change."
        ),
        (
            "Vector retrieval", "Which passage deserves the highest rank?",
            "Save a query, ranked results and a relevance judgement."
        ),
        (
            "Grounded answers", "Does the cited page support the entire answer?",
            "Trace a claim to its page and handle missing evidence."
        ),
        (
            "Retrieval evaluation", "When does the correct passage disappear?",
            "Compare two retrieval choices on the same queries."
        ),
        ("Tool use", "When should the system stop acting?", "Document a bounded run and a failure path."),
        ("Workflow state", "What state survives interruption?", "Demonstrate a workflow with a recovery case."),
        (
            "MCP contracts", "What may the client request?",
            "Provide a read-only integration trace with validated arguments."
        ),
        (
            "Evaluation design", "Which result would falsify the claim?",
            "Provide labelled cases, scoring rules and observed failures."
        ),
        (
            "Safety and permissions", "What evidence establishes authorisation?",
            "Document a safety boundary and its regression check."
        ),
        (
            "Containers", "What survives a clean restart?",
            "Supply reproducible container configuration and verification evidence."
        ),
        (
            "Cloud deployment", "Which costs continue after shutdown?",
            "Provide a costed plan, access boundaries and cleanup evidence."
        ),
        (
            "Operational readiness", "How would you detect a regression?",
            "Supply versioned evidence and a recovery plan."
        ),
        (
            "Portfolio communication", "What can a reviewer verify independently?",
            "Prepare a shareable artifact with a measurable claim and supporting evidence."
        ),
    ]
}
