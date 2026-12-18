# Explorer 0.2.0 local verification

## Latest branding and publication check

The Explorer now uses the package's `man/figures/logo.png` in its header and favicon. A fresh Chromium session confirmed the logo loaded and `#stage` opened in `split` mode; see `brand-split.png`. `check.R` passed all 38 examples, uploads, the state index, and California views. `browser.py` passed its example, proxy, palette, custom geography, California, and mobile checks. The local Debian Shiny installation returned a 404 for its `strftime-min.js` dependency, as noted below; the tested interactions still passed. The first Connect Cloud creation attempt returned HTTP 402 because the account had reached its app limit. After removing the older `glasstabs Connect Workflow` entry, the Explorer deployed as public content. Anonymous Chromium received HTTP 200, loaded the logo and map, started in Split, reported no page errors or 390 px overflow, and passed `browser.py` against the live share URL. See `connect-live.png`.

Source [PrigasG/bloomr at dff1e83](https://github.com/PrigasG/bloomr/tree/dff1e83292acaec502b3fdb88386d6be76435823). No package runtime changes.

- Run setup.R, then check.R from the extracted root in R. The check compares 38 scripts with the code generator, evaluates the examples, checks Shiny object creation and compares key map settings. It skips the final HTML file write. It exercises GeoJSON, GeoPackage, zipped Shapefile and rejection of a ZIP containing a GeoPackage. It checks the 32-state index and repeats all three California views.
- Run Rscript qa/states.R separately for the longer cached geography check. All 30 additional states passed in three views. The full maps contained 1,982 counties or equivalents and 25,858 subdivisions. The two focused views use the first county per state. This is a structural check, not a visual inspection of every polygon.
- Start Explorer, then run python qa/browser.py http://127.0.0.1:PORT/ with the printed port and Playwright Chromium installed. Selected examples, Bergen replay, fixed and updated limits, palette changes, expanded startup, custom layers and California passed locally. A 390 px viewport had no page overflow.
- Upstream R testthat suite passed. Of 13 upstream browser suites, 12 passed unchanged. The original test_seamless.py timed out after clicking an empty SVG corner. The current widget intentionally ignores empty space. A local test copy checked that empty space leaves the level unchanged, then pressed Enter on the parent. That copy passed. The optional seamless-test.patch applies at the package repository root and changes only the test.

Public Connect startup, permissions, server load and real mobile devices remain untested. No deployment was made.

## Area color and upload revision

Chromium exercised the format guide, the empty state, 390 px upload layout, a GeoJSON upload and the return of field selectors. It selected two New Jersey counties and two Bergen municipalities, changed a hex value and checked that the code updated in both views. See preview.png, qa/municipalities.png and qa/upload-preview.png. The external Mapshaper conversion was not exercised. The isolated Debian Shiny installation used a different filename for its strftime script. The local test runtime supplied the matching filename. No change to Shiny is bundled.

## Live color checks

Run python qa/live-colors.py with the local app URL as its argument. The Chromium test uses simulated pointer and input events for a New Jersey county and a Bergen municipality. It checks widget identity, expansion, zoom, selection, dragged offsets, displayed fill and generated R code through incomplete hex input, repeated color edits, shared colors and a burst of picker changes. The immediate preview uses the pinned bloomr 0.2.0 feature and path objects. Rerun this test when upgrading the widget. Changing the geographic layer remains a structural change.

## Live settings and layout revision

Passed check.R (38 examples, uploads, index and California views), browser.py, live-colors.py and settings.py in local R 4.5 and headless Chromium. settings.py verifies unchanged widget identity, county selection, manual offset and camera through display and layout settings; it also exercises local detail, start expanded, data indicators and custom indicators. Both highlighted rows passed a 3 px center-alignment tolerance at desktop width. Split was verified on a 390 px viewport after reload, with code below the map and no horizontal page overflow. The first concurrent color test hit a municipality dropdown readiness race; waiting explicitly for the 70-feature widget resolved it and the repeat passed. Screenshots show the aligned Data and Examples rows. The app uses an adapter for the pinned bloomr 0.2.0 widget; package source is unchanged. Recheck the adapter when upgrading bloomr. Posit Connect deployment remains untested.
