# Feature Specification: Library Loan Renewal

## User Scenarios & Testing _(mandatory)_

### Primary User Story

A borrower must be able to renew an active loan that has not previously been renewed. Successful renewal must extend the existing due date by fourteen calendar days. After successful renewal, display `Loan renewed!` and the new due date to the borrower. A loan may be renewed only once. Refuse renewal if the loan is inactive or has used its renewals; leave its due date unchanged and display `Renewal refused.`.

### Acceptance Criteria

- **AC-001**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower requests renewal of the loan. **Then** The loan is renewed.

  - Source: `references/loan-renewal-conflict/stories.md` line 5

- **AC-002**: **Given** A borrower has an active loan that has not previously been renewed. **When** The borrower successfully renews the loan. **Then** The existing due date of the loan is extended by fourteen calendar days.

  - Source: `references/loan-renewal-conflict/stories.md` line 6

- **AC-003**: **Given** A borrower has an active loan that has not previously been renewed. **When** The loan renewal succeeds. **Then** The borrower is shown `Loan renewed!` and the new due date.

  - Source: `references/loan-renewal-conflict/stories.md` line 7

- **AC-004**: **Given** A borrower has a loan that is inactive or has already used its renewals. **When** The borrower attempts to renew that loan. **Then** The renewal is refused, the loan's due date is left unchanged, and `Renewal refused.` is displayed.

  - Source: `references/loan-renewal-conflict/stories.md` line 10

- **AC-005**: **Given** A borrower has a loan that has already been renewed once. **When** The borrower attempts to renew that loan again. **Then** The second renewal attempt is refused: the loan is not renewed a second time, and its due date is not extended.

  - Source: `references/loan-renewal-conflict/stories.md` line 8

## Requirements _(mandatory)_

### Functional Requirements

- **FR-001**: A borrower must be able to renew an active loan that has not previously been renewed. Successful renewal extends the existing due date by fourteen calendar days, and after successful renewal the system displays `Loan renewed!` and the new due date to the borrower.

  - Source: `references/loan-renewal-conflict/stories.md` lines 5–7

### Business Rules

- **BR-001**: A loan that is inactive or has already used its renewals must not be renewed; its due date stays unchanged and the borrower sees the text `Renewal refused.`

- **BR-002**: A loan may be renewed only once.

### Key Entities _(include if feature involves data)_

**EN-001**
- **NAME** Loan
- **RELATED STATEMENTS** FR-001, BR-001, BR-002
- Source: `references/loan-renewal-conflict/stories.md` lines 5–8, 10
