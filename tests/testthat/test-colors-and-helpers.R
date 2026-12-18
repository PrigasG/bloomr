test_that("bloom_palette validates built-in, custom, diverging, and discrete scales", {
  v <- bloom_palette("viridis", limits = c(0, 100), na_color = "#e5e7eb", na_label = "Missing")
  expect_s3_class(v, "bloomr_palette")
  expect_identical(v$name, "viridis")
  expect_equal(unlist(v$limits), c(0, 100))
  expect_identical(v$naColor, "#E5E7EB")
  expect_identical(v$naLabel, "Missing")
  expect_identical(v$oob, "clamp")

  div <- bloom_palette(c("#DC2626", "#FFF", "#16A34A"), limits = c(-20, 20), midpoint = 0, oob = "na")
  expect_equal(unlist(div$stops), c("#DC2626", "#FFFFFF", "#16A34A"))
  expect_identical(div$midpoint, 0)
  expect_identical(div$oob, "na")

  binned <- bloom_palette("blues", breaks = c(0, 25, 50, 100), labels = c("Low", "Mid", "High"))
  expect_equal(unlist(binned$breaks), c(0, 25, 50, 100))
  expect_equal(unlist(binned$labels), c("Low", "Mid", "High"))

  nb <- bloom_palette("teal", n_breaks = 4)
  expect_identical(nb$nBreaks, 4L)

  expect_error(bloom_palette("unknown"), "palette")
  expect_error(bloom_palette("#123456"), "palette")
  expect_error(bloom_palette(c("#123456", "not-hex")), "palette")
  expect_error(bloom_palette("viridis", limits = c(100, 0)), "limits")
  expect_error(bloom_palette("viridis", limits = c(0, 10), midpoint = 10), "midpoint")
  expect_error(bloom_palette("viridis", limits = c(0, 10), midpoint = -1), "midpoint")
  expect_error(bloom_palette("viridis", na_color = "gray"), "na_color")
  expect_error(bloom_palette("viridis", na_label = ""), "na_label")
  expect_error(bloom_palette("viridis", breaks = c(0, 10), n_breaks = 3), "not both")
  expect_error(bloom_palette("viridis", breaks = c(10, 5, 20)), "increasing")
  expect_error(bloom_palette("viridis", n_breaks = 1), "n_breaks")
  expect_error(bloom_palette("viridis", labels = c("A", "B")), "requires")
  expect_error(bloom_palette("viridis", breaks = c(0, 10, 20), labels = c("Only one")), "2 nonempty")
})

test_that("color precedence and color_mode serialize cleanly for all 8 combinations", {
  rates <- data.frame(geoid = c("34003", "34013"), rate = c(10, 20))

  # 1-4: No data
  expect_identical(bloom_map("nj")$x$colorMode, "data")
  expect_null(bloom_map("nj")$x$bloomColor)
  expect_identical(bloom_map("nj", bloom_areas = "bergen")$x$bloomAreas, list("bergen"))
  expect_identical(bloom_map("nj", bloom_color = "#f90")$x$bloomColor, "#FF9900")
  expect_identical(
    bloom_map("nj", bloom_areas = "bergen", bloom_color = "#F97316")$x$bloomColor,
    "#F97316"
  )

  # 5-8: With data
  m5 <- bloom_map("nj", data = rates, value = "rate")
  expect_identical(m5$x$colorMode, "data")
  m6 <- bloom_map("nj", data = rates, value = "rate", bloom_areas = "bergen")
  expect_identical(m6$x$colorMode, "data")
  m7 <- bloom_map("nj", data = rates, value = "rate", bloom_color = "#F97316")
  expect_identical(m7$x$colorMode, "data")
  expect_identical(m7$x$bloomColor, "#F97316")
  m8 <- bloom_map("nj", data = rates, value = "rate", bloom_areas = "bergen",
                  bloom_color = "#F97316", color_mode = "override")
  expect_identical(m8$x$colorMode, "override")
  expect_error(bloom_map("nj", color_mode = "solid"), "arg")
})

test_that("colors argument accepts bloom_palette and shorthand palette strings", {
  rates <- data.frame(geoid = c("34003", "34013"), rate = c(10, 20))
  p <- bloom_palette("viridis", limits = c(0, 100))
  m1 <- bloom_map("nj", data = rates, value = "rate", colors = p)
  expect_identical(m1$x$palette$name, "viridis")
  expect_equal(unlist(m1$x$palette$limits), c(0, 100))

  m2 <- bloom_map("nj", data = rates, value = "rate", colors = "cividis")
  expect_identical(m2$x$palette$name, "cividis")

  m3 <- bloom_map("nj", data = rates, value = "rate", colors = c("#111111", "#EEEEEE"))
  expect_equal(unlist(m3$x$palette$stops), c("#111111", "#EEEEEE"))

  expect_error(bloom_map("nj", colors = 123), "colors")
})

test_that("bloom_style and plain style lists are both accepted", {
  st <- bloom_style(connector_pattern = "dashed", connector_width = 1.5, dot_size = 3,
                    bloom_outline_color = "#1d4ed8")
  expect_s3_class(st, "bloomr_style")
  m <- bloom_map("nj", style = st)
  expect_identical(m$x$style$connector_pattern, "dashed")
  expect_identical(m$x$style$bloom_outline_color, "#1D4ED8")
  expect_null(bloom_map("nj", style = bloom_style())$x$style)
})

test_that("bloom_animation obeys precedence: explicit top-level > helper > default", {
  anim <- bloom_animation(duration = 800, spread = 1.25, scale = 1.3)
  expect_s3_class(anim, "bloomr_animation")

  m_helper <- bloom_map("nj", animation = anim)
  expect_identical(m_helper$x$duration, 800)
  expect_identical(m_helper$x$bloomSpread, 1.25)
  expect_identical(m_helper$x$bloomScale, 1.3)

  # Explicit top-level argument overrides helper—even when equal to package default (470)
  m_override <- bloom_map("nj", animation = anim, duration = 470, bloom_scale = 1.1)
  expect_identical(m_override$x$duration, 470)
  expect_identical(m_override$x$bloomSpread, 1.25)
  expect_identical(m_override$x$bloomScale, 1.1)

  expect_error(bloom_animation(duration = -5), "duration")
  expect_error(bloom_animation(spread = 2), "spread")
  expect_error(bloom_animation(scale = 0.8), "scale")
  expect_error(bloom_map("nj", animation = list(duration = 500)), "bloom_animation")
})

test_that("initial_state defaults to collapsed and supports expanded", {
  expect_identical(bloom_map("nj")$x$initialState, "collapsed")
  expanded <- bloom_map("nj", initial_state = "expanded", bloom_areas = "bergen", bloom_scale = 1.4)
  expect_identical(expanded$x$initialState, "expanded")
  expect_identical(expanded$x$bloomScale, 1.4)
  expect_error(bloom_map("nj", initial_state = "open"), "arg")
})
