# Design System

Read this before any UI change. The values come from the code; when the two disagree, the code wins and this file needs an update.

**Character:** quiet, neutral chrome around vivid poster art. The one place with its own voice is the ticket stub: cinema gold, cream paper, and typewriter type.

## Color

Tokens live in `MovterPlatformSDK/Sources/MovterUI/Theme/UIColor+Theme.swift`. Each one adapts to light and dark mode.

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `canvas` | `FFFFFF` | `0A0A0B` | Screen background |
| `surface` | `F2F2F7` | `151517` | Cards, fields, skeleton blocks |
| `hairline` | `D7D7DC` | `2A2A2E` | 1 pt borders and dividers |
| `textPrimary` | `1C1C1E` | `F5F5F7` | Titles and body |
| `textSecondary` | `6C6C70` | `8A8A8F` | Supporting copy |
| `accent` | `1C1C1E` | `F5F5F7` | Primary buttons, selected state, tint |
| `onAccent` | `canvas` | `canvas` | Text and icons on `accent` |
| `destructive` | `C0453A` | `D96A5A` | Delete, and "Maybe Later" on a swipe |

- `ticket*` tokens belong to the ticket stub only. Do not use them for ordinary screens.
- In SwiftUI write `Color(uiColor: .textPrimary)`. The ticket tokens also exist directly on `Color`.
- Text over a poster is white on a dark gradient, in both modes.
- A `CGColor` does not adapt. Set it inside `trackInterfaceStyle { … }`, as `ToastView` does.
- Need a new color? Add an adaptive token to the file above. No hex or RGB values in a screen.

## Type

Tokens live in `Typography.swift` and are named for the job, not the size. Use the name that says what the text is, even if another token has the same size.

| Group | Tokens |
| --- | --- |
| Display | `screenTitle` 28, `cardTitle` 24, `sectionHeader` / `emptyStateTitle` 22, `groupHeader` 19 |
| Body | `body`, `rowTitle`, `primaryButton`, `prominentButton` 16 |
| Secondary | `secondaryBody`, `button`, `emphasized`, `metadata` 15 |
| Captions | `caption`, `chip`, `linkButton`, `cellTitle` 14 · `footnote` 13 · `badge` 12 · `microLabel` 11 · `tabLabel` 10 |

- In SwiftUI write `.font(Font(UIFont.rowTitle))`.
- The ticket uses `TicketFonts`: Adamina for the title, Space Mono for the details. Nowhere else.
- Uppercase labels use `microLabel` with tracking of about 1.3.

## Spacing and shape

- Screen side margin: **16**. Common gaps: 8, 12, 14, 16, 20, 24. Full-page placeholders inset 32.
- Corner radius, always with a continuous curve:

| Radius | Use |
| --- | --- |
| 6 | Small poster in a row |
| 10 | Poster in a dense grid, small field |
| 12 | Standard poster, button, card, text field |
| 16–18 | Large card, search bar, folder tile |
| 20 | Swipe card |
| Half the height | Pills, toasts, avatars |

- Touch targets are at least 44 × 44 pt. If the icon is smaller, enlarge the hit area with `contentShape` or button insets.

## Liquid Glass

- Glass is for controls that float over content: navigation bar clusters and the system tab bar. Do not put it on cards, rows, or the ticket.
- Use `GlassNavBarButtonCluster` with `GlassNavBarIconButton` and `GlassNavBarIconMenu`. In UIKit use `UIBarButtonItem.glassCluster`. These hide the system's own bar background, so glass is not drawn twice.
- Keep neighbouring glass shapes in one `GlassEffectContainer`.

## Motion and haptics

| Moment | Value |
| --- | --- |
| Folder or layout change (SwiftUI) | `.spring(response: 0.32, dampingFraction: 0.82)` |
| Swipe card returns | 0.4 s, damping 0.7 |
| Swipe card leaves | 0.35 s, ease in |
| Deck stack settles | 0.3 s, damping 0.8 |
| Small fades | 0.2–0.3 s |
| Poster to details | `PosterTransitionController` |

- Motion explains where something went. Do not add decorative loops; the skeleton pulse is the only one.
- An animation must survive interruption: a second swipe, an undo, or a back gesture in the middle.
- Haptics: light impact when a swipe crosses the commit threshold, selection feedback in `ScorePicker`. Do not add more without a reason.

## Reuse first

`MediaCell`, `ActorCell`, `SkeletonGridView` (loading), `OfflinePlaceholderView` (no network), `ToastView` (confirmation), `ScorePicker`, `RatingStar`, `RatingFormatter`, `ExpandableTextLabel`, `GradientView`. SwiftUI empty states use `ContentUnavailableView`.

Every screen that loads content handles four states: loading, loaded, empty, and failed or offline.

## Accessibility

- An icon-only button needs an `accessibilityLabel` that names the action.
- A custom control needs a value and adjustable actions. `ScorePicker` is the model.
- Never show a state by color alone.
- **Known gaps:** fonts do not scale with Dynamic Type, and animations ignore Reduce Motion. Do not report them as new bugs. New large or repeating motion must respect Reduce Motion.
