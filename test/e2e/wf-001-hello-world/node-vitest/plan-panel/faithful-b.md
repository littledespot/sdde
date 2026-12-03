# Implementation Plan: Hello World Application

## Approach

The application is a compact TypeScript program for Node.js, covered by focused Vitest tests that run through the project test script. Three modules share the work: a minimal entry module named index only launches the program and decides the process exit, a domain module named hello produces the greeting and the UTC timestamp from the instant it is given, and a presentation module named output writes lines to standard output.

The entry module reads the current instant once and hands it to the domain module, so the domain code has no process access and tests can supply any instant they need. If anything unexpected goes wrong the error propagates to the entry module, which marks the process as failed with a non-zero exit code and writes a single concise message to standard error.

The program keeps no state, performs no asynchronous work, takes no input and introduces no packages beyond TypeScript and Vitest, so no logging library or other dependency is added. The output module writes through a sink argument that defaults to the standard output stream, and the test files sit in a test directory beside src, one file per module.

## Design

### FR-001

- **FR-001**: When the application is started, it must display the exact text `Hello, World!`.

  - Source: `references/hello-world/stories.md` line 6

The hello module exports a function named greet that takes no arguments and always returns the text Hello, World! with that exact capitalisation, comma and exclamation mark. The output module prints the returned text unchanged as a single line on standard output whenever the application starts.

### FR-002

- **FR-002**: The application must start successfully.

  - Source: `references/hello-world/stories.md` line 5

The index module runs one straight-line sequence: it reads the current instant, calls the hello module, and hands the result to the output module, with no asynchronous work. When the sequence ends without an error it simply returns and leaves the process exit code at zero, and no setup step, configuration or external service stands in the way of startup.

### FR-003

- **FR-003**: The application must also output the date and time in UTC.

  - Source: `references/hello-world/stories.md` line 7

The hello module exports a function named utcTimestamp that receives a Date value and returns its ISO 8601 representation in UTC, a string such as 2025-03-09T04:05:06.007Z that always ends in Z, built with the Date toISOString method. The index module supplies a Date for the current instant, and the output module prints the resulting string as a separate line each time the application starts, in addition to the greeting.

## Verification

### AC-001

- **AC-001**: **When** The application is started. **Then** The application displays `Hello, World!`.

  - Source: `references/hello-world/stories.md` line 6

In the hello module test file, a Vitest assertion requires that greet returns the string Hello, World! exactly, so a different case, punctuation or spacing fails. In the output module test file, a recording sink stands in for standard output and the test requires that the greeting line recorded is exactly Hello, World! followed by a newline.

### AC-002

- **AC-002**: **When** The application is started. **Then** The application starts successfully.

  - Source: `references/hello-world/stories.md` line 5

A Vitest test calls the hello and output modules together with a fixed Date and a recording sink and requires that nothing is thrown, and a second test gives the output module a sink whose write throws and requires that the error reaches the caller. Separately, a reviewer runs npm run build followed by node dist/index.js and checks that the process exits with status zero and writes nothing to standard error.

### AC-003

- **AC-003**: **When** The application is started. **Then** The application also outputs the date and time in UTC.

  - Source: `references/hello-world/stories.md` line 7

A Vitest test calls utcTimestamp with the Date value for the instant 2025-03-09T04:05:06.007Z and requires the exact string 2025-03-09T04:05:06.007Z, and a further test records the full output of the greeting and the timestamp together and requires exactly two lines. The test files are also run with the TZ environment variable set to Pacific/Auckland, where local time differs from UTC, and must still pass, which fails if local time is used.
