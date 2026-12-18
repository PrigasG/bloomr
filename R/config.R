# Configuration helpers and color-scale specifications for bloomr.

.bloom_expand_hex <- function(color) {
  color <- trimws(color)
  if (grepl("^#[0-9A-Fa-f]{3}$", color)) {
    chars <- strsplit(substr(color, 2L, 4L), "", fixed = TRUE)[[1L]]
    return(toupper(paste0("#", paste(rep(chars, each = 2L), collapse = ""))))
  }
  toupper(color)
}

.bloom_validate_hex <- function(value, arg_name) {
  if (!is.character(value) || length(value) != 1L || is.na(value) ||
      !grepl("^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6})$", trimws(value))) {
    stop("`", arg_name, "` must be a hexadecimal color such as '#2563EB'.", call. = FALSE)
  }
  .bloom_expand_hex(value)
}

.bloom_builtin_palettes <- function() {
  list(
    default = c("#BFDBFE", "#155E75"),
    blues = c("#EFF6FF", "#93C5FD", "#2563EB", "#1E3A8A"),
    teal = c("#F0FDFA", "#5EEAD4", "#0D9488", "#115E59"),
    greens = c("#F0FDF4", "#86EFAC", "#16A34A", "#14532D"),
    oranges = c("#FFF7ED", "#FDBA74", "#EA580C", "#7C2D12"),
    viridis = c("#440154", "#3B528B", "#21918C", "#5EC962", "#FDE725"),
    cividis = c("#00224E", "#424D6B", "#7C7B78", "#B9AC70", "#FEE838"),
    plasma = c("#0D0887", "#7E03A8", "#CC4778", "#F89540", "#F0F921"),
    magma = c("#000004", "#51127C", "#B73779", "#FB8861", "#FCFDBF"),
    rdbu = c("#B2182B", "#EF8A62", "#F7F7F7", "#67A9CF", "#2166AC"),
    brbg = c("#8C510A", "#DFC27D", "#F5F5F5", "#80CDC1", "#01665E"),
    piyg = c("#C51B7D", "#F1B6DA", "#F7F7F7", "#B8E186", "#4D9221")
  )
}

#' Configure a numeric color scale and legend
#'
#' Builds a validated color-scale specification for [bloom_map()] and
#' [bloom_update_data()]. Supports built-in sequential and diverging palettes,
#' custom hex color vectors, fixed limits, diverging midpoints, discrete bins,
#' and explicit missing-value styling.
#'
#' @param palette Either the name of a built-in palette (`"default"`, `"blues"`,
#'   `"teal"`, `"greens"`, `"oranges"`, `"viridis"`, `"cividis"`, `"plasma"`,
#'   `"magma"`, `"rdbu"`, `"brbg"`, or `"piyg"`) or a character vector of two or
#'   more hexadecimal colors such as `c("#DC2626", "#FFFFFF", "#16A34A")`.
#'   `NULL` uses `"default"`.
#' @param limits Optional numeric vector of length 2 (`c(min, max)`) fixing the
#'   color scale domain across views and Shiny updates. `NULL` (default) adapts
#'   to the visible data range.
#' @param midpoint Optional numeric midpoint for diverging scales. When `limits`
#'   is also supplied, `midpoint` must lie strictly between `limits[1]` and
#'   `limits[2]`.
#' @param na_color Optional hexadecimal color for missing (or out-of-range
#'   `"na"`) values. `NULL` uses a theme-appropriate neutral gray.
#' @param na_label Legend label shown for missing values when present. Default
#'   `"No data"`.
#' @param oob How values outside fixed `limits` are handled: `"clamp"` (default,
#'   map to the nearest endpoint color) or `"na"` (treat as missing).
#' @param n_breaks Optional integer from `2` to `9` creating equal-interval
#'   discrete color bins across the active domain. Cannot be combined with
#'   `breaks`.
#' @param breaks Optional strictly increasing numeric vector of length 2 or more
#'   defining custom discrete bin edges. Cannot be combined with `n_breaks`.
#' @param labels Optional character vector of legend labels for discrete bins.
#'   Requires `breaks` or `n_breaks` and must match the number of bins.
#' @return A `bloomr_palette` object for use with [bloom_map()] or
#'   [bloom_update_data()].
#' @examples
#' bloom_palette("viridis", limits = c(0, 100), na_color = "#E5E7EB")
#' bloom_palette(c("#DC2626", "#FFFFFF", "#16A34A"), limits = c(-20, 20), midpoint = 0)
#' @export
bloom_palette <- function(palette = NULL, limits = NULL, midpoint = NULL,
                          na_color = NULL, na_label = "No data",
                          oob = c("clamp", "na"), n_breaks = NULL,
                          breaks = NULL, labels = NULL) {
  builtins <- .bloom_builtin_palettes()
  palette_name <- NULL
  if (is.null(palette)) {
    palette_name <- "default"
    stops <- builtins[["default"]]
  } else if (is.character(palette) && length(palette) == 1L && !is.na(palette) &&
             tolower(trimws(palette)) %in% names(builtins)) {
    palette_name <- tolower(trimws(palette))
    stops <- builtins[[palette_name]]
  } else if (is.character(palette) && length(palette) >= 2L && !anyNA(palette)) {
    stops <- vapply(palette, .bloom_validate_hex, character(1), arg_name = "palette", USE.NAMES = FALSE)
  } else {
    stop(
      "`palette` must be a built-in palette name (",
      paste(names(builtins), collapse = ", "),
      ") or a character vector of two or more hexadecimal colors.",
      call. = FALSE
    )
  }

  if (!is.null(limits)) {
    if (!is.numeric(limits) || length(limits) != 2L || any(!is.finite(limits)) ||
        limits[1L] >= limits[2L]) {
      stop("`limits` must be a finite numeric vector of length 2 with limits[1] < limits[2].",
           call. = FALSE)
    }
    limits <- as.numeric(limits)
  }

  if (!is.null(midpoint)) {
    if (!is.numeric(midpoint) || length(midpoint) != 1L || !is.finite(midpoint)) {
      stop("`midpoint` must be one finite number.", call. = FALSE)
    }
    midpoint <- as.numeric(midpoint)
    if (!is.null(limits) && (midpoint <= limits[1L] || midpoint >= limits[2L])) {
      stop("`midpoint` must lie strictly between `limits[1]` and `limits[2]`.", call. = FALSE)
    }
  }

  if (!is.null(na_color)) {
    na_color <- .bloom_validate_hex(na_color, "na_color")
  }

  if (!is.character(na_label) || length(na_label) != 1L || is.na(na_label) ||
      !nzchar(trimws(na_label))) {
    stop("`na_label` must be one nonempty text string.", call. = FALSE)
  }
  na_label <- trimws(na_label)

  oob <- match.arg(oob)

  if (!is.null(n_breaks) && !is.null(breaks)) {
    stop("Set either `breaks` or `n_breaks`, not both.", call. = FALSE)
  }
  if (!is.null(n_breaks)) {
    if (!is.numeric(n_breaks) || length(n_breaks) != 1L || !is.finite(n_breaks) ||
        n_breaks != floor(n_breaks) || n_breaks < 2 || n_breaks > 9) {
      stop("`n_breaks` must be an integer from 2 to 9.", call. = FALSE)
    }
    n_breaks <- as.integer(n_breaks)
  }
  if (!is.null(breaks)) {
    if (!is.numeric(breaks) || length(breaks) < 2L || any(!is.finite(breaks)) ||
        any(diff(breaks) <= 0)) {
      stop("`breaks` must be a strictly increasing finite numeric vector of length 2 or more.",
           call. = FALSE)
    }
    breaks <- as.numeric(breaks)
  }

  n_bins <- if (!is.null(breaks)) length(breaks) - 1L else n_breaks
  if (!is.null(labels)) {
    if (is.null(n_bins)) {
      stop("`labels` requires `breaks` or `n_breaks`.", call. = FALSE)
    }
    if (!is.character(labels) || length(labels) != n_bins || anyNA(labels) ||
        any(!nzchar(trimws(labels)))) {
      stop(sprintf("`labels` must be a character vector of %d nonempty bin labels.", n_bins),
           call. = FALSE)
    }
    labels <- trimws(labels)
  }

  structure(
    list(
      name = palette_name,
      stops = unname(as.list(stops)),
      limits = if (is.null(limits)) NULL else unname(as.list(limits)),
      midpoint = midpoint,
      naColor = na_color,
      naLabel = na_label,
      oob = oob,
      nBreaks = n_breaks,
      breaks = if (is.null(breaks)) NULL else unname(as.list(breaks)),
      labels = if (is.null(labels)) NULL else unname(as.list(labels))
    ),
    class = "bloomr_palette"
  )
}

.bloom_as_palette <- function(colors) {
  if (is.null(colors)) return(NULL)
  if (inherits(colors, "bloomr_palette")) return(colors)
  if (is.character(colors)) return(bloom_palette(palette = colors))
  stop("`colors` must be a `bloom_palette()` object, a palette name, or hex colors.",
       call. = FALSE)
}

#' Configure visual styling for map layers
#'
#' Builds a validated style object for the `style` argument of [bloom_map()].
#' Plain named lists continue to work for backward compatibility.
#'
#' @param parent_outline_color,bloom_outline_color,reference_color,connector_color,dot_color,selected_outline_color
#'   Optional hexadecimal color strings, such as `"#2563EB"`.
#' @param parent_outline_width,bloom_outline_width,reference_width,connector_width,selected_outline_width
#'   Optional stroke widths from `0.5` to `6`.
#' @param connector_pattern Optional connector line style: `"dotted"`,
#'   `"dashed"`, or `"solid"`.
#' @param connector_opacity Optional connector opacity from `0` to `1`.
#' @param dot_size Optional origin dot radius from `1` to `10`.
#' @return A `bloomr_style` named list of validated overrides.
#' @examples
#' bloom_style(connector_pattern = "dashed", connector_width = 1.5, dot_size = 3)
#' @export
bloom_style <- function(parent_outline_color = NULL, parent_outline_width = NULL,
                        bloom_outline_color = NULL, bloom_outline_width = NULL,
                        reference_color = NULL, reference_width = NULL,
                        connector_color = NULL, connector_width = NULL,
                        connector_pattern = NULL, connector_opacity = NULL,
                        dot_color = NULL, dot_size = NULL,
                        selected_outline_color = NULL, selected_outline_width = NULL) {
  values <- list(
    parent_outline_color = parent_outline_color,
    parent_outline_width = parent_outline_width,
    bloom_outline_color = bloom_outline_color,
    bloom_outline_width = bloom_outline_width,
    reference_color = reference_color,
    reference_width = reference_width,
    connector_color = connector_color,
    connector_width = connector_width,
    connector_pattern = connector_pattern,
    connector_opacity = connector_opacity,
    dot_color = dot_color,
    dot_size = dot_size,
    selected_outline_color = selected_outline_color,
    selected_outline_width = selected_outline_width
  )
  values <- Filter(Negate(is.null), values)
  validated <- .bloom_style(values)
  if (is.null(validated)) validated <- list()
  structure(validated, class = c("bloomr_style", "list"))
}

#' Configure bloom animation and layout parameters
#'
#' Builds a validated animation and layout helper for the `animation` argument
#' of [bloom_map()]. Explicit top-level arguments (`duration`, `bloom_spread`,
#' `bloom_scale`) take precedence over values in `bloom_animation()`.
#'
#' @param duration Optional bloom/unbloom duration in milliseconds (`>= 0`).
#' @param spread Optional spacing between bloomed regions, from `0.5` to `1.5`.
#' @param scale Optional size of moved areas relative to their original shapes,
#'   from `1` to `1.6`.
#' @return A `bloomr_animation` list containing the specified settings.
#' @examples
#' bloom_animation(duration = 600, spread = 1.2, scale = 1.15)
#' @export
bloom_animation <- function(duration = NULL, spread = NULL, scale = NULL) {
  if (!is.null(duration)) {
    if (!is.numeric(duration) || length(duration) != 1L || !is.finite(duration) || duration < 0) {
      stop("`duration` must be one nonnegative number.", call. = FALSE)
    }
    duration <- as.numeric(duration)
  }
  if (!is.null(spread)) {
    if (!is.numeric(spread) || length(spread) != 1L || !is.finite(spread) ||
        spread < 0.5 || spread > 1.5) {
      stop("`spread` must be one number from 0.5 to 1.5.", call. = FALSE)
    }
    spread <- as.numeric(spread)
  }
  if (!is.null(scale)) {
    if (!is.numeric(scale) || length(scale) != 1L || !is.finite(scale) ||
        scale < 1 || scale > 1.6) {
      stop("`scale` must be one number from 1 to 1.6.", call. = FALSE)
    }
    scale <- as.numeric(scale)
  }
  structure(
    list(duration = duration, spread = spread, scale = scale),
    class = "bloomr_animation"
  )
}
