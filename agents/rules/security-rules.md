# Security Rules (iOS)

Read this when you touch networking, storage, secrets, web views, imported files, or dependencies.

## Secrets
- The repository is public. Never commit `Config/Secrets.xcconfig`, `GoogleService-Info.plist`, or a key inside Swift code, a test, a log, or a doc.
- `TMDB_API_KEY` is copied into `Info.plist`, so anyone with the app can read it. That is accepted for TMDb. A key that must stay secret needs a server between the app and the service.
- If a secret reaches a commit, tell the user to revoke it. Removing it from the latest commit is not enough.

## Network
- HTTPS only. Do not add an App Transport Security exception.
- Build requests with `TMDBRequestBuilder` and `URLQueryItem` or Alamofire parameters. Do not join user text into a URL string.
- Treat every response as untrusted: decode into typed models, handle missing fields, and never force-unwrap.
- Keep request logging inside `#if DEBUG`, and never log the API key, a header that holds it, or a full URL that contains it.

## Stored data
- Reviews, watchlists, and favorites are the user's private data. They stay on the device unless the user exports them.
- Passwords and tokens go to the Keychain, never to `UserDefaults` or a JSON file.
- Write files with `.atomic`, so a crash cannot leave half a library.
- Deleting the library must delete every store that holds the user's data. Check this when you add a store.

## Imported files and web content
- A picked file (such as a Letterboxd export) is untrusted. Call `startAccessingSecurityScopedResource` and its matching stop, limit the size, and handle broken rows without a crash.
- Never use a name from inside an archive as a path without checking that it stays in the target folder.
- `WKWebView` loads only the trailer. Do not inject user or API text into HTML or JavaScript, and do not add a script message handler without a reason.
- Before you open an external URL, check that its scheme is `https`.

## Privacy
- Ask for a permission only when the user starts the feature that needs it, with a clear usage text in `Info.plist`.
- If you collect or share new data, tell the user that the privacy manifest and App Store privacy answers must change.

## Dependencies
- The app has two: Alamofire and SwiftfulLoadingIndicators. Before you add another, show that Apple's frameworks cannot do the job, and ask.
- Commit both `Package.resolved` files.
