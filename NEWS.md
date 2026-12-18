# bloomr 0.2.0

## New features

- Bloom local areas from the parent's current expanded or dragged position by default. Use `local_origin = "original"` for the former behavior.
- Show keyboard focus along each map shape without a rectangular outline, and double-click a shape at the deepest level to return one bloom level.
- Explore 30 additional states with 2024 Census county and subdivision maps.
- Find state codes and county IDs with `bloom_states()` and `bloom_counties()`.
- Pass Shapefile and single-layer GeoPackage paths directly to `bloom_map()`.

- Add a color-scale engine via `bloom_palette()`, supporting built-in sequential and diverging palettes (`"default"`, `"blues"`, `"teal"`, `"greens"`, `"oranges"`, `"viridis"`, `"cividis"`, `"plasma"`, `"magma"`, `"rdbu"`, `"brbg"`, `"piyg"`), custom hex vectors, fixed `limits` preserved across Shiny updates, asymmetric diverging `midpoint`, discrete `breaks`/`n_breaks` with custom `labels`, `oob = "clamp"` or `"na"`, and explicit `na_color`/`na_label` legend swatches.
- Support single-level custom `sf` and GeoJSON maps by omitting `parent` (`parent = NULL`), dissolving the overall outline automatically and blooming individual areas directly.
- Support `parent_label` in two-level custom geography so parent IDs can remain codes while displaying readable region names.
- Add `initial_state = "expanded"` to `bloom_map()` so Quarto reports, R Markdown documents, and presentations can open directly in the bloomed view.
- Add backward-compatible configuration helpers `bloom_style()` and `bloom_animation()`, with precedence: explicit top-level argument > helper value > package default.
- Extend `bloom_check_data()` to validate IDs against custom `sf`/GeoJSON geographies as well as `view = "state_county"` and `view = "county_local"`.
- Allow `bloom_update_data()` to update the active `colors` palette and limits (while preserving existing fixed `limits` when `colors` is omitted).

## Analytical integrity, reliability, and performance

- Establish clear color precedence (`color_mode = c("data", "override")`): when numeric `data` and `bloom_color` are both supplied, numeric fills are preserved by default and `bloom_color` highlights the outlines of bloomed areas (unless overridden by `style$bloom_outline_color`). Pass `color_mode = "override"` for solid fills over numeric data; incompatible numeric legends are automatically suppressed or annotated.
- Validate `data` and `tooltip_data` IDs against the selected county's local areas in `view = "county_local"` and against overview areas in `view = "state_county"`.
- Replace ad-hoc pending updates with a unified Shiny command queue (buffering commands before widget mount by ID and maintaining FIFO order per instance with coalescing and clean `destroy()` cleanup).
- Compute numeric color domains once per level instead of scanning features on every polygon.
- Strengthen `sf` polygon repair and union handling with safe `GEOMETRYCOLLECTION` polygon extraction and planar GEOS fallback when `s2` leaves self-intersections unresolved.
- Fix static `"select county"` ARIA labels to use the active geographic unit (county, municipality, subdivision, region, or area).
- Validate `id` in `bloom_select()` and optimize `man/figures/logo.png` size.


# bloomr 0.1.0

- Explore hierarchical geographic maps with smooth bloom, drag, zoom, and return animations.
- Keep original boundaries, origin dots, and dotted connectors visible by default.
- Use the included New Jersey and Texas examples, or supply custom `sf` or GeoJSON polygons.
- Display numeric indicators with configurable legend titles and units, and check geographic IDs before mapping.
- Embed maps in Shiny, update values without resetting positions, and save portable HTML reports.
- Use light styling by default, with optional dark mode, labels, and keyboard controls.
- Add optional tooltip details from indicator data or a separate table, without writing HTML.
- Try custom geography with an included GeoJSON spatial file and a short example.
- Browse the package reference and guides through the pkgdown website.
- Use a seamless, toolbar-free map by default; request the bordered card and full toolbar when needed.
- Explore a linked Shiny dashboard showing Bloom beside ggplot2 and Plotly, with shared county selection.
- Choose whether local regions bloom from the original geographic location or the expanded parent position (`local_origin`).
- Use `view = "state_county"` to stop at counties or `view = "county_local"` to start with one county and bloom its municipalities or subdivisions.
- Choose specific county or local-area IDs with `bloom_areas` while the remaining areas stay in their parent map; use `bloom_color` for a fixed highlight fill.
- Show the built-in numeric color legend automatically with indicator data, or hide it with `show_legend = FALSE`.
- Set the widget dimensions, starting map zoom, and bloom spacing independently; add visual examples to the README.
- Compare original and enlarged blooms in a full county population dashboard with ggplot2 and Plotly.
- Update bloom size and spacing through `bloom_update_bloom()` without resetting the current map or selected region.
- Update legend titles and units along with indicators through `bloom_update_data()`.
- Keep multiple widget instances independent when they share an in-memory geographic source.
- Optionally style parent, moved, reference, and selected outlines, connectors, and origin dots with one `style` list.
