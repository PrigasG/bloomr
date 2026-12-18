# Bloom release lab

Run this app after installing the development version of `bloomr` containing the state patch, plus `shiny`, `glasstabs`, and `sf`:

```r
shiny::runApp(system.file("examples", "release-lab", package = "bloomr"))
```

From a source checkout, install that checkout first, then run `shiny::runApp("inst/examples/release-lab")`. The first map loads automatically. **Apply map settings** loads later changes, and **Reload same map** gives a warm-cache comparison. The first Census map may download boundaries. Set `options(bloomr.cache_dir = tools::R_user_dir("bloomr", "cache"))` before launching to reuse downloads across R sessions.

The app loads the first map automatically and exercises 32 supported states, three view modes, county selection, selective bloom, numeric data and tooltips, appearance controls, proxy actions, keyboard and pointer interaction, SVG export, and review notes. The **Compare locations** tab displays two independently chosen locations side by side. The values shown as indicators are synthetic test values. California's local areas are Census county subdivisions, not incorporated city limits.

The load card reports R map construction time and whether the browser widget rendered. It does not measure animation frame rate. Use the checklist and browser Performance panel to record lag, interaction response, and memory use; download review notes before closing the app.
