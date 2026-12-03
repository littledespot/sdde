# Implementation Plan: Library Loan Renewal

## Approach

The feature is a small TypeScript program for Node.js in which a loanRegistry domain module keeps every loan in memory and is the only place that changes one, and a thin main entry module that only takes a renewal request, calls the registry's single requestRenewal operation and hands the outcome to presentation. The registry checks each request before touching any loan, and no database, file or other storage is involved.

A separate presentation module turns the registry's outcome into plain text, either Loan renewed! followed by the new due date or Renewal refused., and the entry module writes that text to an output it is handed. Any need for the current date is met through an injected clock, and the due date arithmetic works only on the stored due date.

A refusal is an ordinary typed outcome with a reason, whereas an unexpected error is allowed to escape, makes the process exit unsuccessfully and is reported once on stderr as a single short error, with no other logging. Vitest suites, started with the project test script, exercise the real registry with only the clock replaced by a fixed one, and every test builds its own registry.

## Design

### UO-001

- **UO-001**: After a successful renewal, the borrower sees the message `Loan renewed!` together with the loan's new due date.

The formatOutcome function in the presentation module renders a renewed outcome as the exact text Loan renewed! followed by one space and the new due date written year-month-day, and it produces that text for a renewed outcome only, so a borrower never sees the success message after a refusal.

### FR-001

- **FR-001**: A borrower must be able to renew an active loan that has not previously been renewed.

  - Source: `references/loan-renewal/stories.md` line 5

The requestRenewal operation in loanRegistry accepts a loan identifier and, for a loan that is active and whose renewalCount is zero, moves the due date forward, records the renewal and returns an outcome tagged renewed that carries the new due date, so every such loan can be renewed.

### FR-002

- **FR-002**: Refuse renewal if the loan is inactive or has previously been renewed; leave its due date unchanged and display `Renewal refused.` to the borrower.

  - Source: `references/loan-renewal/stories.md` line 9

The requestRenewal operation tests the loan for being inactive or already renewed before it changes anything, and in either case returns an outcome tagged refused with the reason inactiveLoan or alreadyRenewed and leaves the stored due date as it was, while formatOutcome turns every refused outcome into the exact text Renewal refused. for the borrower.

### BR-001

- **BR-001**: A loan may be renewed only once.

Each loan record holds a renewalCount that starts at zero and that requestRenewal raises to one only on a successful renewal, and any loan whose count is already one is refused, which caps a loan at a single renewal.

### BR-002

- **BR-002**: Successful renewal must extend the existing due date by fourteen calendar days.

When requestRenewal succeeds it adds fourteen calendar days to the existing due date, held as a UTC calendar date so month ends, year ends and leap days carry over correctly regardless of the host time zone, and it writes the new date and the raised renewalCount as one atomic step.

## Verification

### AC-001

- **AC-001**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower requests to renew the loan. **Then** The loan is renewed.

  - Source: `references/loan-renewal/stories.md` line 5

A Vitest case builds a registry with a single active loan that has a renewalCount of zero, calls requestRenewal for it and expects an outcome tagged renewed and a renewalCount of one afterwards. It fails if a loan that qualifies is refused or is left as it was.

### AC-002

- **AC-002**: **Given** A borrower has an active loan that has already been renewed once. **When** The borrower requests another renewal of the loan. **Then** The loan is not renewed a second time.

  - Source: `references/loan-renewal/stories.md` line 8

A Vitest case renews an active loan, repeats requestRenewal for it and expects an outcome tagged refused with the reason alreadyRenewed, with the due date and renewalCount identical to what the first renewal produced. It fails if the repeat request moves the due date again or raises the count above one.

### AC-003

- **AC-003**: **Given** A borrower has a loan that is inactive or has previously been renewed. **When** The borrower requests to renew the loan. **Then** Renewal is refused, the loan's due date is left unchanged, and `Renewal refused.` is displayed.

  - Source: `references/loan-renewal/stories.md` line 9

A table-driven Vitest case runs through it.each over an inactive loan and an already renewed loan, and for each it sends the request through the entry module with a captured output and expects the text Renewal refused. as the only text written and the stored due date equal to its original value. A refusal that changes the date or prints anything else fails the case.

### AC-004

- **AC-004**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower successfully renews the loan. **Then** The existing due date is extended by fourteen calendar days.

  - Source: `references/loan-renewal/stories.md` line 6

A table-driven Vitest case with a fixed clock renews an active loan for each of three stored due dates and expects 2027-03-20 to become 2027-04-03, 2026-12-30 to become 2027-01-13 and 2028-02-20 to become 2028-03-05, which covers a month end, a year end and a leap February. Any extension other than fourteen days fails one of the rows.

### AC-005

- **AC-005**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower renews the loan successfully. **Then** The system displays `Loan renewed!` and the new due date to the borrower.

  - Source: `references/loan-renewal/stories.md` line 7

A Vitest case sends a renewal request for an active loan with a renewalCount of zero and a due date of 2027-03-20 through the entry module with a captured output and expects the written text to equal Loan renewed! 2027-04-03 exactly. The case fails if the message is absent or reworded or if the date is absent or wrong.
