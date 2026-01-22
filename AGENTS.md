AGENTS for listtodo (Flutter / Dart)
=================================

Purpose
-------
This document instructs both humans and autonomous agents working in this
repository. It focuses on practical commands (build, test, lint), coding
style guidance, agent boundaries, and safety rules. Agents consuming this
file should follow the rules exactly.

Quick facts
-----------
- Language: Dart (Flutter)
- Layout: lib/, test/, android/, ios/, build/ (standard Flutter project)
- Important: This repo currently has no top-level analysis_options.yaml or
  .editorconfig. Agents should not add major dependencies or CI without
  asking maintainers.

Prerequisites
-------------
- Flutter SDK installed and on PATH (stable channel recommended)
- Dart SDK (bundled with Flutter)
- Tools: dart, flutter, an editor with Dart/Flutter LSP

Common commands
---------------
- Install dependencies
  - flutter pub get

- Format code (local and CI)
  - dart format .
  - CI check: dart format --output=none --set-exit-if-changed .

- Static analysis
  - flutter analyze
  - dart analyze

- Run all tests
  - flutter test

- Run a single test file (preferred for speed and determinism)
  - flutter test test/<path_to_test>.dart
    Example: flutter test test/widget_test.dart

- Run a single test by name (regex match)
  - flutter test -n "MyTestNameRegex"
    Example: flutter test -n "adds a todo"

- Run a single test and stop on first failure / verbose
  - flutter test --verbose -n "pattern"

- Run tests with extra VM options / env
  - flutter test --dart-define=KEY=VALUE

Notes about running single tests
--------------------------------
- Prefer a file path when possible. Use -n for test name pattern matching.
- When debugging flakiness, run with --verbose and consider
  flutter test --run-skipped

Editor & IDE
------------
- VS Code: Dart & Flutter extensions. Enable "Format on Save" (delegates to
  dart format).
- IntelliJ / Android Studio: Dart plugin; enable format-on-save or use the
  keyboard shortcut for formatting.

Code Style (Dart / Flutter) - Must follow
---------------------------------------
Follow Effective Dart. Agents and humans should adhere strictly to these
rules when editing or adding code.

Formatting
- Run `dart format .` before committing. Use trailing commas to tighten
  widget formatting.

Imports
- Order imports with a blank line between groups:
  1) Dart SDK imports (e.g. dart:async, dart:convert)
  2) Package imports (e.g. package:flutter/..., package:provider/...)
  3) Project-relative imports (e.g. package:listtodo/... or ../widgets/...)
- Prefer `package:` imports for files in the same package rather than
  relative imports when possible.

Naming & Files
- Files: snake_case (e.g. todo_list_screen.dart, db_helper.dart)
- Public classes / enums / typedefs: UpperCamelCase
- Methods / variables / parameters: lowerCamelCase
- Constants and enum values: lowerCamelCase (use all-caps only for
  platform/interop constants where conventional)

Types & Null-safety
- Use explicit types for public APIs and function signatures. Prefer
  non-nullable types and `final` for local variables.
- Avoid `dynamic` unless there is no viable alternative. Do not use
  `as dynamic` or other unsafe casts to silence the analyzer.

Widgets & State
- Prefer const constructors and `const` where possible.
- Keep build() methods short; extract complex subtrees to private widgets.

Error handling
- Never swallow exceptions silently. Avoid empty catch blocks.
- Catch the narrowest exception type you can. Use `rethrow` to preserve the
  original stack when re-throwing.
- Log technical details with debugPrint or a logging package; show friendly
  messages to users.

Asynchronous code
- Use async/await and handle errors properly. Avoid unawaited futures; if
  intentionally unawaited, annotate with a comment or use `unawaited()`.

Tests
- Tests live in test/ and should mirror lib/ structure when practical.
- Use setUp/tearDown for fixtures. Prefer small, deterministic unit tests.
- For widget tests, use widgetTester.pumpWidget and keep the test harness
  minimal. Mock external IO where practical.

Dependencies
- Prefer stable, well-maintained packages. When adding a dependency,
  prefer minor or patch upgrades and consult maintainers for major bumps.
- Run `flutter pub upgrade` and then tests after changing dependencies.

Agent-specific rules (critical)
-------------------------------
Agents must follow these explicit boundaries. Violations should abort and
notify a human.

Never (🚫)
- Commit secrets, credentials, or files that look like secrets (.env, keys).
- Modify generated folders (build/, .dart_tool/, .gradle/) or vendor dirs.
- Remove or delete tests to force CI to pass.
- Force-push to protected branches (main/master) or bypass review rules.

Ask first (⚠️)
- Database schema changes or migrations
- Adding new major dependencies to pubspec.yaml
- Modifying CI workflows or build pipelines
- Any breaking API change affecting public interfaces

Git workflow for agents
----------------------
- Branch naming: feature/<short-desc> or fix/<short-desc>
- Commit messages: short imperative subject and body when needed. Prefixes
  recommended: feat:, fix:, test:, docs:.

Pull Request requirements
- Ensure local analysis and tests pass before creating a PR.
- Include tests for behavior changes.
- Summarize what changed and why in the PR body and reference issue numbers.

CI recommendations (suggested)
-----------------------------
Example minimal GitHub Actions job for this Flutter project:

name: CI
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: 'stable'
      - run: flutter pub get
      - run: dart format --output=none --set-exit-if-changed .
      - run: flutter analyze
      - run: flutter test --reporter=compact

Security
--------
- Never commit secrets. If detected, stop and notify maintainers.
- Consider adding secret-detection in CI (e.g. trufflehog or GitHub secret
  scanning).

Project layout (recommended)
---------------------------
lib/
├── main.dart
├── models/
├── screens/
├── widgets/
├── providers/ (or services/)
└── utils/

test/
├── widget_test.dart
├── unit/
└── integration/

Cursor & Copilot rules
----------------------
- No .cursor/rules/ or .cursorrules found in this repository at the time of
  writing. If you add Cursor rules, place them in .cursor/rules/ and describe
  usage here.
- No .github/copilot-instructions.md detected. If Copilot is used, add a
  file at .github/copilot-instructions.md and document allowed behaviors.

If something is missing
------------------------
- If you expect analysis_options.yaml, .editorconfig, or CI workflows in this
  repo, they are currently absent. Propose minimal configs and request
  permission before committing them.

References & examples
---------------------
- Derived from Effective Dart and Flutter documentation. Key ideas: put
  developer commands early, be explicit about agent boundaries, and include
  examples for running single tests.

Appendix: Quick Commands
-----------------------
- Install deps: flutter pub get
- Format: dart format .
- Analyze: flutter analyze
- Run all tests: flutter test
- Run single test file: flutter test test/widget_test.dart
- Run tests matching a name: flutter test -n "adds a todo"
