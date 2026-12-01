//! The smallest published specification a plan can be made from, and a closed form of its questions.

/// A specification with two covered records (an acceptance criterion and a functional requirement) and nothing else.
pub const specification =
    "# Feature Specification: Loans\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nA story.\n\n### Acceptance Criteria\n\n- **AC-001**: **When** The app starts. **Then** It works.\n\n## Requirements _(mandatory)_\n\n### Functional Requirements\n\n- **FR-001**: The app must start.";

/// A closed form of the specification's questions, as the engine renders one: its front matter says closed, it offers two
/// options, and its answer region holds the key of the first.
pub const closed_form =
    "---\nschemaVersion: clarification-form/v1\nclarificationId: S01\nstage: spec\nrequestedStatus: closed\n---\n\n# S01 — Specification clarification\n\n## Question (engine-owned)\n\nWhich?\n\n## Why this is required (engine-owned)\n\nBecause.\n\n## Allowed answer (engine-owned)\n\nEnter one option key.\n- a: First\n- b: Second\nChange requestedStatus to closed to answer, or use open with defer: <reason> or cancel with cancel: <reason>.\n\n## Answer (user-editable)\n\n<!-- sdd:answer:start -->\na\n<!-- sdd:answer:end -->\n";
