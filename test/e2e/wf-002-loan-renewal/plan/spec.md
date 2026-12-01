# Feature Specification: Library Loan Renewal

## User Scenarios & Testing _(mandatory)_

### Primary User Story

A borrower must be able to renew an active loan that has not previously been renewed. Successful renewal must extend the existing due date by fourteen calendar days. After successful renewal, display `Loan renewed!` and the new due date to the borrower. A loan may be renewed only once. Refuse renewal if the loan is inactive or has previously been renewed; leave its due date unchanged and display `Renewal refused.`.

### Acceptance Criteria

- **AC-001**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower requests to renew the loan. **Then** The loan is renewed.

  - Source: `references/loan-renewal/stories.md` line 5

- **AC-002**: **Given** A borrower has an active loan that has already been renewed once. **When** The borrower requests another renewal of the loan. **Then** The loan is not renewed a second time.

  - Source: `references/loan-renewal/stories.md` line 8

- **AC-003**: **Given** A borrower has a loan that is inactive or has previously been renewed. **When** The borrower requests to renew the loan. **Then** Renewal is refused, the loan's due date is left unchanged, and `Renewal refused.` is displayed.

  - Source: `references/loan-renewal/stories.md` line 9

- **AC-004**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower successfully renews the loan. **Then** The existing due date is extended by fourteen calendar days.

  - Source: `references/loan-renewal/stories.md` line 6

- **AC-005**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower renews the loan successfully. **Then** The system displays `Loan renewed!` and the new due date to the borrower.

  - Source: `references/loan-renewal/stories.md` line 7

### User-Visible Outcomes

- **UO-001**: After a successful renewal, the borrower sees the message `Loan renewed!` together with the loan's new due date.

## Requirements _(mandatory)_

### Functional Requirements

- **FR-001**: A borrower must be able to renew an active loan that has not previously been renewed.

  - Source: `references/loan-renewal/stories.md` line 5

- **FR-002**: Refuse renewal if the loan is inactive or has previously been renewed; leave its due date unchanged and display `Renewal refused.` to the borrower.

  - Source: `references/loan-renewal/stories.md` line 9

### Business Rules

- **BR-001**: A loan may be renewed only once.

- **BR-002**: Successful renewal must extend the existing due date by fourteen calendar days.

### Key Entities _(include if feature involves data)_

**EN-001**
- **NAME** Loan
- **RELATED STATEMENTS** FR-001, FR-002, BR-001, BR-002
- Source: `references/loan-renewal/stories.md` lines 5–6, 8–9
