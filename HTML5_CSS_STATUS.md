# Menta 2.2 — HTML/CSS/JavaScript status

This revision keeps the original Win32/GDI architecture and custom Menta
renderer. It does not embed Blink, Gecko, WebKit or another full browser engine.
It improves CSS commonly needed by contemporary sites, but is not a claim of
full HTML Living Standard, CSS or ECMAScript conformance.

## Changes in 2.2

- CSS custom properties (`--name`) preserve case-sensitive names, inherit and
  resolve through `var(--name, fallback)` with recursion/cycle and output limits.
- Initial Flexbox subset: `display:flex`/`inline-flex`, row/column and reverse
  directions, `flex-grow`, `flex-basis`, simplified `flex`, `justify-content`,
  `align-items`, and `gap`/`row-gap`/`column-gap`. Horizontal growth and basic
  alignment are implemented; column layout stacks items.
- Initial Grid subset: `display:grid`/`inline-grid`, `grid-template-columns` with
  fixed lengths, `fr`, `auto`, approximate `minmax()` and bounded `repeat()`,
  plus column and row gaps. Implicit row placement is sequential.
- JavaScript memory and execution hardening: Duktape heap budget 64 MiB, 2.5 s
  cooperative execution deadline per script, 8 s cumulative bytecode deadline per
  document, 2 MiB source budget and at most 32 scripts. Removed direct file I/O
  and process-launch functions from the page-visible `vulto` object.
- `fetch` and `XMLHttpRequest` remain synchronous GET-only APIs. They reject
  cross-origin URLs and redirects because CORS is not implemented, using the
  actual document origin rather than `<base href>`; XHR methods
  other than GET are rejected rather than silently treated as GET.
- Existing improvements retained: selector combinators `+` and `~`, nested
  unconditional `@media screen`/`@media all`, safer skipping of unknown at-rules,
  and HTML parsing correction for the trailing slash on non-void elements.

## Limits and caveats

- JavaScript is executed by Duktape, with ES5.1 and partial later-language
  features depending on its configuration; there is no complete event loop, ES
  module loader, functional timer system, or full DOM event dispatch. The timeout
  hook interrupts bytecode; it cannot interrupt the compilation routine itself,
  although total source is limited to 2 MiB. A synchronous network call can still
  occupy the UI thread until the WinINet timeout.
- Flexbox does not yet implement full `flex-wrap`, `flex-shrink`, all sizing rules,
  or all cross-axis stretch semantics. Grid does not implement explicit rows,
  areas, full auto-placement, intrinsic sizing or the complete track-sizing
  algorithm. Unsupported functions may fall back to simplified behavior.
- Responsive `@media` conditions such as `min-width`, transitions/animations,
  box shadows/filters, web fonts, SVG layout/painting, canvas and multimedia are
  not implemented to browser-standard behavior. `srcset`/`picture` selection is
  a deterministic fallback and does not evaluate `media`, `type`, `sizes` or
  `w`/`x` descriptors.
- The runtime is not an OS-level sandbox and the Menta engine does not reproduce
  Chromium/Firefox security architecture. Keep JavaScript disabled for untrusted
  sites when it is not required.

## Verification

New regression coverage in `tests/tests.cpp` checks custom-property inheritance,
`var()` fallback, computed Flex/Grid styles, basic flex growth and grid column
geometry, rejected direct/cross-origin redirects, GET-only XHR, infinite-loop
timeout, and JavaScript heap exhaustion. The sources were updated in an
environment without MSVC/Windows SDK, so the Windows test suite and executable
rebuild are still required before treating the change as runtime-verified.
`Build_Vulto2.bat` runs the internal suite and records source/executable hashes
when built on Windows.
