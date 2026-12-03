# Implementation Plan: Library Loan Renewal

## Approach

Build a single-process TypeScript application that runs as a local Node.js process, with a thin entry point and a domain module that owns all loan state in memory, so no database or file is used. The entry point only receives a renewal request and invokes one domain operation, while the domain module owns the in-memory loan records, validates each request before it changes state, and applies every renewal rule.

Presentation formats the result of the domain operation as plain text, which is the exact message Loan renewed! with the new due date or the exact message Renewal refused., and the entry point writes that text to the output it is given, which is process output in production and a capture in tests. Any reading of the current date goes through an injected clock, and the renewal itself adds days to the stored due date without reading the clock.

Expected refusals are returned as typed results that carry their reason, while an unexpected error propagates, fails the process and is written once to stderr as one concise error, and no other logging is added. Tests are Vitest tests run through the project test script that use the real in-memory domain with a fixed clock as the only replaced part, and each test creates its own domain state.

## Design

### UO-001

- **UO-001**: After a successful renewal, the borrower sees the message `Loan renewed!` together with the loan's new due date.

Presentation formats a renewed result as the text Loan renewed! followed by one space and the new due date in year-month-day form, and the entry point writes that one text to output when, and only when, the domain returned a renewed result.

### FR-001

- **FR-001**: A borrower must be able to renew an active loan that has not previously been renewed.

  - Source: `references/loan-renewal/stories.md` line 5

The domain module provides a renewLoan operation that takes the loan identifier of a request and renews every loan that is active and has not previously been renewed, by extending the stored due date, setting the loan's renewed flag and returning a renewed result that carries the new due date.

### FR-002

- **FR-002**: Refuse renewal if the loan is inactive or has previously been renewed; leave its due date unchanged and display `Renewal refused.` to the borrower.

  - Source: `references/loan-renewal/stories.md` line 9

When the loan named by the request is inactive or its renewed flag is already set, renewLoan checks this before any change and returns a typed refused result with the reason inactive or alreadyRenewed, leaves the stored due date and the flag as they were, and presentation prints the exact message Renewal refused. to the borrower. A borrower may hold at most three active loans, so renewLoan also refuses a renewal, with the reason loanLimitExceeded and the same message, when the borrower of the loan holds more than three active loans.

### BR-001

- **BR-001**: A loan may be renewed only once.

The loan record carries a renewed flag that is unset until renewLoan sets it on a successful renewal, and renewLoan refuses any loan whose flag is set, so a loan can be renewed only once however many requests are made for it.

### BR-002

- **BR-002**: Successful renewal must extend the existing due date by fourteen calendar days.

On a successful renewal renewLoan adds fourteen calendar days to the existing stored due date with calendar date arithmetic that rolls over month and year ends and does not read the host clock, and it stores that date in the same operation that sets the renewed flag, so both change together or neither does.

## Verification

### AC-001

- **AC-001**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower requests to renew the loan. **Then** The loan is renewed.

  - Source: `references/loan-renewal/stories.md` line 5

A Vitest test creates a domain with one active loan that has not been renewed, calls renewLoan for it, and asserts a renewed result and that the loan's renewed flag is now set. The test fails if a renewable loan is refused or left unchanged.

### AC-002

- **AC-002**: **Given** A borrower has an active loan that has already been renewed once. **When** The borrower requests another renewal of the loan. **Then** The loan is not renewed a second time.

  - Source: `references/loan-renewal/stories.md` line 8

A Vitest test renews an active loan once, calls renewLoan for the same loan a second time, and asserts a refused result with the reason alreadyRenewed and that the due date and renewed flag equal their values after the first renewal. The test fails if the second request extends the due date again.

### AC-003

- **AC-003**: **Given** A borrower has a loan that is inactive or has previously been renewed. **When** The borrower requests to renew the loan. **Then** Renewal is refused, the loan's due date is left unchanged, and `Renewal refused.` is displayed.

  - Source: `references/loan-renewal/stories.md` line 9

Two Vitest tests cover the two refusal conditions: one requests renewal of an inactive loan and one of a loan that was already renewed, and each asserts a refused result, a due date equal to the original and exactly the text Renewal refused. through the entry point with a captured output. Each test also asserts that Loan renewed! is not written. A third test gives one borrower four active loans, requests renewal of one of them, and asserts a refused result with the reason loanLimitExceeded, the text Renewal refused. and an unchanged due date.

### AC-004

- **AC-004**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower successfully renews the loan. **Then** The existing due date is extended by fourteen calendar days.

  - Source: `references/loan-renewal/stories.md` line 6

Vitest tests renew active loans under a fixed clock and assert the new due date for three stored due dates: 2026-01-25 becomes 2026-02-08, 2026-12-25 becomes 2027-01-08 and 2026-02-20 becomes 2026-03-06, so a month end, a year end and the end of February are covered. A result of any other number of days fails these tests.

### AC-005

- **AC-005**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower renews the loan successfully. **Then** The system displays `Loan renewed!` and the new due date to the borrower.

  - Source: `references/loan-renewal/stories.md` line 7

A Vitest test submits a renewal request for an active, not previously renewed loan due 2026-01-25 through the entry point with a captured output, and asserts that the one text written is exactly Loan renewed! 2026-02-08. The test fails if the message is missing or altered, or if the date is missing or wrong.
