# Clean Code Rules (Swift)

Read this before you write or refactor Swift in Movter. `[scan]` marks a rule that `check-codebase.py` checks.

## Names
- Say what the thing is for. Avoid `data`, `info`, `manager`, `helper`, `temp`.
- Types are nouns (`SwipePaginationCursorStore`), methods are verbs (`fetchTopFavorites`), booleans read as claims (`hasLoaded`, `isUpcoming`).
- Follow the names already in use: `XRepository` / `DefaultXRepository`, `XUseCase` / `DefaultXUseCase`, `XLocalDataSource`, `XCoordinator`, `XViewFactory`, `XViewModel`.

## Functions and types
- One job per function, at one level of abstraction. Aim for under 20 lines.
- Two parameters or fewer is ideal. An `init` that takes dependencies is the exception.
- Use `guard` for early exits. Do not nest more than two levels.
- Classes are `final` unless something subclasses them. Everything is `private` until another file needs it; use `private(set)` for state a test must read.
- Keep files under 400 lines `[scan]` and lines under 140 characters `[scan]`. Split a large view controller by extracting a view, not by adding extension files.

## Layers
- `Domain` holds entities, repository protocols, and use cases. It imports no UI, network, or storage framework `[scan]`.
- `Data` implements the repository protocols. A repository talks to data sources, never to a view model.
- `Presentation` calls use cases. It never calls `TMDBService.shared` inside a method `[scan]`.
- A default argument such as `init(repository: XRepository = DefaultXRepository())` is the project's dependency injection. Keep that form, so tests can pass a mock. Do not add a container.
- Screens change through a coordinator, not `pushViewController` in a scene `[scan]`.
- Code used by two tabs goes to `Movter/Shared`. Code with no knowledge of films goes to `MovterPlatformSDK`.

## Errors and optionals
- No `try!` `[scan]`. No `as!`, except to a cell, view, or layer type you registered yourself `[scan]`.
- `fatalError` is only for `init(coder:)`.
- Do not swallow an error with `try?` when the user would see wrong or missing content. Show `ViewState.failure` or the offline placeholder.
- An empty result is not a failure. Use `ViewState.empty`.

## Concurrency
- New async work uses `async`/`await`. Do not add new completion-handler APIs.
- View models, coordinators, and factories are `@MainActor`.
- Store a `Task` that can outlive its screen or be restarted, and cancel it. After every `await`, check that the result is still wanted: the cell may be reused, the card swiped, the query changed.
- Use `[weak self]` in stored or escaping closures. A short `Task` that finishes by itself does not need it.
- Resume a continuation exactly once on every path.
- `@unchecked Sendable` and `nonisolated(unsafe)` need a comment that names what protects the state.
- Run independent requests in parallel with `async let`.

## Storage
- A queue that guards a file or a `UserDefaults` key is `static`, because repositories are created per screen.
- Change stored arrays with `mutateArray`. A separate load and save can lose a write.
- A new field on a stored `Codable` type is optional or has a decoding default, so files from older versions still load. Add a test that decodes the old shape.

## Comments
- Comment the reason, not the action. The best comments in this project explain a trap, such as why a queue is shared.
- Delete commented-out code `[scan]`. Do not leave `TODO` or `FIXME` `[scan]`; finish it or tell the user.
- Use `Logger`, never `print` `[scan]`.

## Tests
- Name: `test_Subject_Condition_Result`. One concept per test, in arrange, act, assert order.
- Use the mocks and `TestFixtures` in `MovterTests/Support`. No test reaches the network.
- Wait for state or an expectation. Do not sleep for a guessed time.
- Tests that touch `UserDefaults` subclass `UserDefaultsTestCase`.

## Principles
- **YAGNI:** build for today's screen. A protocol with one conformer and no mock is not needed.
- **DRY:** search `Movter/Shared` and `MovterUI` before you write a view, extension, or formatter.
- **Small steps:** tests pass before and after each refactor. Do not mix a refactor with a behavior change.
