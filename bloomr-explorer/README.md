# bloomr Explorer 0.2.0

Explore 32 states, change a map, and copy its R code. This is a standalone Shiny app for a public Posit Connect deployment. The app has no account, AWS, Pins, or database requirements.

## Run locally

Extract the entire ZIP. Open a fresh R session with this directory as the working directory. Use R 4.1 or later. Tests used R 4.5.0. Run these lines separately.

```r
source("setup.R")
source("run.R")
```

Setup installs missing CRAN dependencies and places the two bundled R packages in a project-local library. The sf package needs GDAL, GEOS and PROJ. On Windows use the CRAN binary where available. Stop the app before running `source("check.R")` in a fresh session. Run the scripts under examples/ after setup. To use those scripts in a later session, add the local library with `.libPaths(c(normalizePath("local-library"), .libPaths()))` and set `options(bloomr.cache_dir = normalizePath("explorer/cache"))`.

## Live settings

Explore and Appearance share the same map. Change labels, theme, color, canvas border, guides, outlines, line pattern, toolbar, dragging, duration or zoom while expanded. Duration applies to the next animation. Data lets you change indicators, legends, palettes and tooltips in place. Custom geography also supports live indicator changes.

Start expanded opens a collapsed map when enabled. Turning it off changes the starting state in the generated code and on the next map. Use Reset map to collapse the current one. Embed geography affects the generated script and the next widget build. Changing the underlying geography, geographic hierarchy, example or data source can load a new map. Restore defaults starts a fresh session in Split.

## Color individual counties and municipalities

On Explore, pick counties, turn on **Color selected areas** and choose each swatch or type a six-digit hex color. Press Bloom once, then adjust the swatches or enter complete six-digit hex values. The map stays expanded and retains zoom, selection and dragged positions. Changing the selected areas recalculates their layout in place. To work with municipalities, choose **County to local**, pick the county and select local areas. The color controls follow the current geography. Turn off the switch to return to the Appearance settings.

Split shows the corresponding R code. One color uses bloom_color. Multiple colors use geographic IDs and a custom palette. Color group numbers identify swatches only and have no statistical meaning. Use Data for numeric indicators.

Under Custom geography, choose Upload polygons and press the information icon for [Mapshaper](https://mapshaper.org/) conversion instructions. File-specific controls appear once Explorer reads the layer.

## Try it

1. Explorer opens in Split. Click Bloom, select a county and double-click it for local areas. Reset map restores the map position. Restore defaults reloads the entire session and clears uploads.
2. Select California, State to county and Los Angeles. Under Appearance enable Use bloom color. Turn Canvas border on and off. The switch uses the native card appearance including its status line and background. County and local outlines have separate switches.
3. Change to County to local and select a county. For NJ try Bergen with 70 municipalities. Texas and the 30 additional states use Census subdivisions, which can differ from municipalities.
4. Adjust spread or size while bloomed. These use the Shiny proxy. Preview, Code and Split share one configuration. Split stacks the code below the map on phones. R code reproduces settings, not manual dragging or navigation history.
5. Data uses NJ county indicators and a live ID match count. Custom geography offers three examples and file uploads. For the two grid samples and uploads, download the corresponding GeoJSON alongside the script. In the file chooser select that downloaded copy.
6. Example 19 demonstrates proxy updates. Example 20 requires Pandoc for self-contained HTML export. Copied scripts for new states require sf and internet access on first use unless the cache is configured. The code panel offers the bundled package for download. Install its prerequisites and then install the tarball with `install.packages(file.choose(), repos = NULL, type = "source")`.

## Test the new release

Open Examples in Split. Each of the 38 examples has an R script in examples/. To run a standalone Shiny script with source(), use print.eval = TRUE. Click a shape to bloom. Empty map space leaves the level unchanged.

| Examples | What to verify |
| --- | --- |
| 21 to 23 | Start expanded. Drag a county before opening it. Compare the local origin at the moved and original positions. |
| 24 to 27 | Compare clamped outliers with missing values. In 25, zero falls 25% along the ramp. In 26, look for three labeled bands. |
| 28 to 31 | Compare Bergen's outline, solid highlight, all-solid fills and explicit purple outline. Check whether the legend still describes the fills. |
| 32 and 33 | Compare 24 individual polygons with four named parent districts. |
| 34 | The explicit 470 ms duration wins over the helper's 1,200 ms. Spread remains 1.1. |
| 35 | Wait for Bergen's 70 municipalities. Replay should return to the same view. |
| 36 | Halve values and check that the legend stays at 0 to 100. Restore values with the second button and check for 0 to 120. |
| 37 and 38 | Compare automatic bins with a custom three-color ramp. |

For a free-form test, open Data, choose Scale test and adjust the advanced controls. Check the generated code after every change. See qa/RESULTS.md for automated coverage.

## Publish to Posit Connect Cloud

Only publish the explorer/ folder. Use the RStudio Publish button with explorer/app.R open or source deploy.R and explicitly call the helper using your registered account and server. The helper requests public viewing. Pass `app_visibility = "private"` when testing a private deployment.

```r
source("deploy.R")
rsconnect::accounts()
# Replace both values with the Connect account and server you intend to use.
# publish_explorer(account = "ACCOUNT", server = "SERVER")
```

Check that all 32 ZIP files and both source packages are included. The host must support sf and the package dependencies in app.R. With different installed versions the worker installs the bundled pure-R source packages into its temporary library on first startup. Allow time for that step. If local installation is disabled, have the host provision the exact versions through its package repository. No runtime download of the bundled packages is required. After deployment, check cold start, download links, map interaction and small-screen layout. Verify public viewing from a signed-out browser.

## Public uploads and limits

Use public, non-sensitive polygons only. Supported formats are GeoJSON, a single spatial layer in a GeoPackage, and a flat ZIP with one Shapefile and matching .shx, .dbf and .prj. Limits include 5 MB per upload, 12 MB declared extracted size, 1,500 features, 100 parents and 160,000 coordinate rows. Use a known CRS and distinct parent and child IDs. Keep uploaded data out of deployment files. The upload is processed in-session, extracted files are temporary, and the app does not write uploads to the shared geography cache. Downloaded GeoJSON includes attributes. Host logging, resource limits and retention are controlled by Connect. Configure process memory, request size and concurrency limits before anonymous use. Upload tests used ordinary sample files, not adversarial inputs.

## Maintenance and sources

- [bloomr 0.2.0](https://github.com/PrigasG/bloomr/commit/dff1e83292acaec502b3fdb88386d6be76435823) built from the merged source without rebuilding vignettes. NJ Office of GIS and Texas Census boundary notices are in the package COPYRIGHTS file.
- [glasstabs 0.4.2](https://github.com/PrigasG/glasstabs/tree/8b387e5d4a470043866ca8b972fff2f33484e7bc). Both source archives retain package licenses.
- [Census 2024 cartographic boundaries](https://www.census.gov/geographies/mapping-files/2024/geo/carto-boundary-file.html), 1:500,000. Cached files include national state and county layers and 30 state subdivision layers. Use for visualization only. The preview function caches up to four prepared public layers per worker using a local copy of the pinned bloomr function. Review that adapter if changing bloomr. qa/catalog.R rebuilds the dropdown index from the app directory.
- [Census Vintage 2023 county estimates](https://www2.census.gov/programs-surveys/popest/datasets/2020-2023/counties/totals/co-est2023-alldata.csv). NJ population, births and deaths use POPESTIMATE2023, BIRTHS2023 and DEATHS2023. Growth is 100 times the change relative to POPESTIMATE2020, rounded to two decimal places. Clinic visits, scale scores and the asymmetric midpoint example are synthetic. The service area demo comes from bloomr. The school and planning grids are fictional.
