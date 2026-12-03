# Layer 3 - animate_sketch() (v2.0 Tier C: motion)
# "Boil" a sketch plot: render it many times, shifting every roughening seed by
# a per-frame amount, so the whole drawing shimmers and re-draws itself like a
# hand-animated cel (the classic "boiling line"). The shift rides on the global
# `ggsketch.seed_jitter` option, which resolve_seed() adds to every resolved
# seed - explicit or inherited - so a plot boils even when its layers set their
# own seeds. Frame 1 uses jitter 0, so it is identical to the static render.
#
# Output is vector-safe in spirit (each frame is an ordinary device render) and
# needs no new hard dependency: frames are stitched into a GIF when gifski or
# magick is installed, otherwise the frame paths are returned for the user to
# assemble.

# Per-frame jitter: a large prime stride keeps successive frames visually
# decorrelated while staying fully reproducible.
.boil_stride <- 997L

# Pick a PNG device opener, preferring ragg (better antialiasing + font
# handling) and falling back to grDevices::png with a cairo type when present.
pick_png_device <- function(device = NULL) {
  use <- device
  if (is.null(use)) {
    use <- if (requireNamespace("ragg", quietly = TRUE)) "ragg" else "png"
  }
  if (identical(use, "ragg")) {
    if (!requireNamespace("ragg", quietly = TRUE)) {
      cli::cli_abort('{.arg device} = "ragg" needs the {.pkg ragg} package.')
    }
    return(function(path, width, height, units, res, background) {
      ragg::agg_png(path, width = width, height = height, units = units,
                    res = res, background = background)
    })
  }
  # On macOS, capabilities("cairo") can report TRUE even when XQuartz is absent
  # (causing grDevices::png(type = "cairo") to fail to load cairo.so). Always
  # use native quartz on Darwin, and cairo on Linux/Windows when available.
  if (identical(Sys.info()[["sysname"]], "Darwin")) {
    return(function(path, width, height, units, res, background) {
      grDevices::png(path, width = width, height = height, units = units,
                     res = res, bg = background, type = "quartz")
    })
  }
  png_type <- if (isTRUE(capabilities("cairo"))) "cairo" else NULL
  function(path, width, height, units, res, background) {
    grDevices::png(path, width = width, height = height, units = units,
                   res = res, bg = background, type = png_type)
  }
}

# Validate animation timing arguments shared by animate_sketch() and
# boil_gganimate().
validate_anim_timing <- function(nframes, fps, call = rlang::caller_env()) {
  if (!is.numeric(nframes) || length(nframes) != 1L ||
      is.na(nframes) || !is.finite(nframes) ||
      nframes < 2 || nframes > .Machine$integer.max) {
    cli::cli_abort(
      "{.arg nframes} must be a single finite number >= 2.",
      call = call
    )
  }
  if (!is.numeric(fps) || length(fps) != 1L ||
      is.na(fps) || !is.finite(fps) || fps <= 0) {
    cli::cli_abort(
      "{.arg fps} must be a single finite number > 0.",
      call = call
    )
  }
  list(nframes = as.integer(nframes), fps = as.double(fps))
}

# Validate optional seed argument shared by animate_sketch() and
# boil_gganimate(). Returns NULL or a finite double so downstream arithmetic
# can avoid 32-bit integer overflow.
validate_anim_seed <- function(seed, call = rlang::caller_env()) {
  if (is.null(seed)) return(NULL)
  if (!is.numeric(seed) || length(seed) != 1L ||
      is.na(seed) || !is.finite(seed)) {
    cli::cli_abort(
      "{.arg seed} must be {.code NULL} or a single finite number.",
      call = call
    )
  }
  as.double(seed)
}

# Open a frame device, run `draw_fn()`, and guarantee the opened device is
# closed even on error or user interrupt (never leaks open devices).
render_frame_file <- function(open_dev, path, width, height, units, res,
                              background, draw_fn) {
  open_dev(path, width, height, units, res, background)
  dev_id <- grDevices::dev.cur()
  tryCatch(
    draw_fn(),
    finally = if (dev_id %in% grDevices::dev.list()) grDevices::dev.off(dev_id)
  )
}

# Stitch frames into a GIF (gifski or magick), or return the frame paths.
assemble_animation <- function(frames, file, fps, loop, renderer,
                                width_px, height_px) {
  have_gifski <- requireNamespace("gifski", quietly = TRUE)
  have_magick <- requireNamespace("magick", quietly = TRUE)

  pick <- renderer
  if (pick == "auto") {
    pick <- if (have_gifski) "gifski" else if (have_magick) "magick" else "none"
  }
  if (is.null(file) || pick == "none") {
    if (!is.null(file) && renderer == "auto" && pick == "none") {
      cli::cli_warn(c(
        "Neither {.pkg gifski} nor {.pkg magick} is installed.",
        "i" = "Returning the {length(frames)} frame path{?s} instead of writing {.path {file}}."
      ))
    }
    return(invisible(frames))
  }

  if (pick == "gifski") {
    if (!have_gifski) cli::cli_abort("{.pkg gifski} is not installed.")
    gifski::gifski(frames, gif_file = file, width = width_px,
                   height = height_px, delay = 1 / fps, loop = isTRUE(loop),
                   progress = FALSE)
  } else if (pick == "magick") {
    if (!have_magick) cli::cli_abort("{.pkg magick} is not installed.")
    # magick::image_animate() only accepts an fps that divides 100; snap to the
    # nearest such value (gifski has no such limit).
    valid <- c(1L, 2L, 4L, 5L, 10L, 20L, 25L, 50L, 100L)
    fps2  <- valid[which.min(abs(valid - fps))]
    if (fps2 != fps) {
      cli::cli_inform(c("i" = "{.pkg magick} requires fps to divide 100; using {fps2} instead of {fps}."))
    }
    imgs <- magick::image_read(frames)
    anim <- magick::image_animate(imgs, fps = fps2,
                                  loop = if (isTRUE(loop)) 0L else 1L,
                                  optimize = TRUE)
    magick::image_write(anim, path = file)
  }
  invisible(file)
}

#' Animate a sketch plot by boiling, wiping, or drawing strokes
#'
#' Renders a ggplot built with ggsketch geoms `nframes` times with one of three
#' motion styles:
#'
#' * `"boil"`: shifts every roughening seed by a per-frame amount so the whole
#'   drawing shimmers and re-draws itself like a hand-animated cel (the classic
#'   "boiling line" effect). Because the shift is added to *every* resolved seed
#'   -- whether a layer set its own `seed` or inherited the global one -- a plot
#'   boils without any change to its code. Frame 1 reproduces the static plot
#'   exactly.
#' * `"draw_on"`: progressively reveals the finished drawing behind a moving
#'   wipe (`"lr"`, `"rl"`, `"bt"`, `"tb"`, `"diag"`, or `"radial"`).
#' * `"draw_strokes"`: draws each sketch stroke along its arc length,
#'   sketching outlines before hatching fills while keeping paper grounds and
#'   transparent backgrounds intact from frame 1. Frame `nframes` reproduces the
#'   static render exactly.
#'
#' Frames are stitched into a GIF when \pkg{gifski} or \pkg{magick} is installed
#' (neither is a hard dependency); otherwise the frame image paths are returned
#' so you can assemble them yourself. Everything is reproducible: the same `seed`
#' yields the same animation.
#'
#' @param plot A ggplot object using ggsketch geoms.
#' @param nframes Number of frames. Default 12.
#' @param fps Frames per second in the output GIF. Default 10.
#' @param type Motion type: `"boil"` (re-seed the wobble each frame so the whole
#'   drawing shimmers), `"draw_on"` (progressively reveal the finished drawing
#'   behind a moving wipe), or `"draw_strokes"` (progressively draw each sketch
#'   stroke along its arc length).
#' @param direction For `type = "draw_on"`, how the drawing is revealed: a
#'   straight wipe `"lr"` (left-to-right, default), `"rl"`, `"bt"`
#'   (bottom-to-top) or `"tb"`; a diagonal wipe `"diag"` (top-left to
#'   bottom-right); or `"radial"` (a circular iris opening from the centre).
#'   Ignored (with a warning if supplied) when `type` is `"boil"` or
#'   `"draw_strokes"`.
#' @param easing For `type = "draw_on"` and `type = "draw_strokes"`, the pacing
#'   of the reveal across frames: `"linear"` (constant speed, default),
#'   `"ease_in"` (start slow), `"ease_out"` (end slow), or `"ease_in_out"`
#'   (slow at both ends).
#' @param file Output GIF path. If `NULL` (default), no GIF is written and the
#'   frame paths are returned invisibly.
#' @param width,height,units,res Frame size and resolution, passed to the
#'   graphics device (`units` one of `"in"`, `"cm"`, `"mm"`, `"px"`).
#' @param background Frame background colour. Default `"white"`.
#' @param device Graphics device: `"ragg"` (default when installed) or `"png"`.
#' @param seed Optional integer seed shifting the animation's roughening
#'   sequence (`NULL`, the default, keeps the reference frame identical to the
#'   static render; `seed = 1L` also matches the static render, while other
#'   values shift all resolved seeds deterministically for `"boil"`,
#'   `"draw_on"`, and `"draw_strokes"`).
#' @param renderer GIF backend: `"auto"` (default), `"gifski"`, `"magick"`, or
#'   `"none"` (always return frame paths).
#' @param loop Loop the GIF forever? Default `TRUE`.
#' @return Invisibly, the GIF path (when written) or a character vector of frame
#'   image paths.
#' @export
#' @examples
#' \donttest{
#' library(ggplot2)
#' p <- ggplot(mpg, aes(class)) +
#'   geom_sketch_bar(fill = "#7BAFD4", seed = 1L) +
#'   theme_sketch()
#' # Write a GIF if gifski/magick is available, else get frame paths back:
#' gif <- animate_sketch(p, nframes = 8, file = tempfile(fileext = ".gif"))
#' }
animate_sketch <- function(plot,
                           nframes    = 12L,
                           fps        = 10,
                           type       = c("boil", "draw_on", "draw_strokes"),
                           direction  = c("lr", "rl", "bt", "tb", "diag",
                                          "radial"),
                           easing     = c("linear", "ease_in", "ease_out",
                                          "ease_in_out"),
                           file       = NULL,
                           width      = 7,
                           height     = 5,
                           units      = "in",
                           res        = 120,
                           background = "white",
                           device     = NULL,
                           seed       = NULL,
                           renderer   = c("auto", "gifski", "magick", "none"),
                           loop       = TRUE) {
  dir_supplied <- !missing(direction)
  type         <- match.arg(type)
  direction    <- match.arg(direction)
  easing       <- match.arg(easing)
  renderer     <- match.arg(renderer)
  if (dir_supplied && type %in% c("boil", "draw_strokes")) {
    cli::cli_warn('{.arg direction} is ignored when {.code type = "{type}"}.')
  }
  is_ggplot <- tryCatch(
    getExportedValue("ggplot2", "is_ggplot"),  # ggplot2 >= 3.5.2
    error = function(e) ggplot2::is.ggplot      # older releases
  )
  if (!is_ggplot(plot)) {
    cli::cli_abort("{.arg plot} must be a {.cls ggplot} object.")
  }
  timing   <- validate_anim_timing(nframes, fps)
  nframes  <- timing$nframes
  fps      <- timing$fps
  seed_val <- validate_anim_seed(seed)

  # When seed is NULL, base_offset = 0L so frame 1 matches the static render.
  # When seed is explicitly given, shift by (seed - 1) mod (2^31 - 1) via
  # seed_offset() (double arithmetic, never overflows 32-bit int), so seed = 1L
  # still matches the static render while distinct seeds give distinct sequences.
  base_offset <- if (is.null(seed_val)) 0L else seed_offset(seed_val, -1)

  frame_dir <- tempfile("ggsketch_frames_")
  dir.create(frame_dir)
  pad    <- max(2L, nchar(as.character(nframes)))
  frames <- file.path(frame_dir,
                      sprintf(paste0("frame_%0", pad, "d.png"), seq_len(nframes)))

  open_dev <- pick_png_device(device)

  if (type == "boil") {
    # Save and restore the jitter option (frame 1 == static render when seed is
    # NULL or 1L).
    old_jit <- getOption("ggsketch.seed_jitter")
    on.exit(options(ggsketch.seed_jitter = old_jit), add = TRUE)
    # Frame cache: the build (stats, scales, layout) is seed-independent - only
    # the *draw* reads the jitter - so compute it once and re-table per frame
    # instead of rebuilding the whole plot each time.
    built <- ggplot2::ggplot_build(plot)
    for (f in seq_len(nframes)) {
      jit <- seed_offset(base_offset, as.double(f - 1L) * as.double(.boil_stride))
      options(ggsketch.seed_jitter = jit)
      render_frame_file(open_dev, frames[f], width, height, units, res,
                        background, function() {
        grid::grid.newpage()
        grid::grid.draw(ggplot2::ggplot_gtable(built))
      })
    }
    options(ggsketch.seed_jitter = old_jit)
  } else if (type == "draw_strokes") {
    # draw_strokes: progressively reveal strokes along their arc length via the
    # ggsketch.reveal option. Frame cache builds stats/scales/layout once and
    # re-tables per frame; frame nframes has reveal = 1 (bit-for-bit static
    # render) while paper grounds and transparent backgrounds stay intact from
    # frame 1.
    old_rev <- getOption("ggsketch.reveal")
    on.exit(options(ggsketch.reveal = old_rev), add = TRUE)
    old_jit <- getOption("ggsketch.seed_jitter")
    if (!is.null(seed_val)) {
      on.exit(options(ggsketch.seed_jitter = old_jit), add = TRUE)
      options(ggsketch.seed_jitter = base_offset)
    }
    built <- ggplot2::ggplot_build(plot)
    for (f in seq_len(nframes)) {
      reveal <- ease_fraction(f / nframes, easing)
      options(ggsketch.reveal = reveal)
      render_frame_file(open_dev, frames[f], width, height, units, res,
                        background, function() {
        grid::grid.newpage()
        grid::grid.draw(ggplot2::ggplot_gtable(built))
      })
    }
    options(ggsketch.reveal = old_rev)
    if (!is.null(seed_val)) {
      options(ggsketch.seed_jitter = old_jit)
    }
  } else {
    # draw_on: the wobble is fixed (built once on the frame device so physical
    # paper ruling sees the exact frame dimensions); each frame reveals a
    # growing fraction of the finished drawing.
    if (!is.null(seed_val)) {
      old_jit <- getOption("ggsketch.seed_jitter")
      on.exit(options(ggsketch.seed_jitter = old_jit), add = TRUE)
      options(ggsketch.seed_jitter = base_offset)
    }
    state <- new.env(parent = emptyenv())
    state$grb    <- NULL
    state$canvas <- background
    for (f in seq_len(nframes)) {
      reveal <- ease_fraction(f / nframes, easing)
      render_frame_file(open_dev, frames[f], width, height, units, res,
                        background, function() {
        if (is.null(state$grb)) {
          state$grb    <- ggplot2::ggplotGrob(plot)
          state$canvas <- grob_canvas(state$grb, background)
        }
        draw_reveal(state$grb, reveal, direction, state$canvas)
      })
    }
    if (!is.null(seed_val)) {
      options(ggsketch.seed_jitter = old_jit)
    }
  }

  width_px  <- if (units == "px") width  else round(width  * res / dev_per_inch(units))
  height_px <- if (units == "px") height else round(height * res / dev_per_inch(units))

  out <- assemble_animation(frames, file, fps, loop, renderer, width_px, height_px)
  if (!is.null(file) && identical(out, file) && file.exists(file)) {
    unlink(frame_dir, recursive = TRUE)
  }
  invisible(out)
}

# Recursively inspect a background grob (rectGrob, SketchPolygonGrob, or gTree
# from element_sketch_rect() / element_sketch_paper()) for its fill colour.
extract_grob_fill <- function(g) {
  if (is.null(g) || !is.list(g)) return(NULL)
  for (cand in list(g$gp$fill, g$fill_gp$col)) {
    if (!is.null(cand) && length(cand) >= 1L && !is.na(cand[[1L]])) {
      return(cand[[1L]])
    }
  }
  if (inherits(g, "gTree") && length(g$children) > 0L) {
    for (ch in g$children) {
      f <- extract_grob_fill(ch)
      if (!is.null(f)) return(f)
    }
  }
  NULL
}

# Pull the plot's canvas (plot.background) colour out of a built ggplotGrob, so
# the reveal mask matches the drawing's own ground rather than a guessed colour.
grob_canvas <- function(grob, fallback) {
  bg <- tryCatch({
    idx <- which(grob$layout$name == "background")
    if (length(idx) == 0L) NULL else grob$grobs[[idx[1L]]]
  }, error = function(e) NULL)
  fill <- extract_grob_fill(bg)
  if (is.null(fill) || length(fill) != 1L || is.na(fill)) fallback else fill
}

# Test whether a colour is fully opaque (alpha == 255). Returns FALSE for NA,
# NULL, "transparent", or translucent colours.
is_opaque_colour <- function(col) {
  if (is.null(col) || length(col) != 1L || is.na(col)) return(FALSE)
  if (identical(tolower(col), "transparent")) return(FALSE)
  rgba <- tryCatch(grDevices::col2rgb(col, alpha = TRUE), error = function(e) NULL)
  if (is.null(rgba)) return(FALSE)
  rgba["alpha", 1L] >= 255L
}

# Check whether the active graphics device supports alpha viewport masks
# (R >= 4.1 on ragg, cairo png, pdf, etc.).
device_supports_alpha_mask <- function() {
  if (getRversion() < "4.1.0") return(FALSE)
  caps <- tryCatch(grDevices::dev.capabilities(), error = function(e) NULL)
  if (is.null(caps) || is.null(caps$masks)) return(FALSE)
  isTRUE("alpha" %in% as.character(caps$masks)) || isTRUE(caps$masks)
}

# Build the alpha-mask grob for the revealed region of a draw_on frame.
reveal_mask_grob <- function(reveal, direction) {
  gp <- grid::gpar(fill = "black", col = NA)
  if (direction == "radial") {
    w_in    <- as.numeric(grid::convertWidth(grid::unit(1, "npc"), "inches"))
    h_in    <- as.numeric(grid::convertHeight(grid::unit(1, "npc"), "inches"))
    rmax_in <- 0.5 * sqrt(w_in^2 + h_in^2) * 1.02
    rad_in  <- reveal * rmax_in
    return(grid::circleGrob(
      x = grid::unit(0.5, "npc"),
      y = grid::unit(0.5, "npc"),
      r = grid::unit(rad_in, "inches"),
      gp = gp
    ))
  }
  if (direction == "diag") {
    k     <- 2 * reveal - 1
    sq    <- matrix(c(0, 0, 1, 0, 1, 1, 0, 1), ncol = 2L, byrow = TRUE)
    showp <- clip_halfplane(sq, a = 1, b = -1, c = k)
    if (nrow(showp) < 3L) return(NULL)
    return(grid::polygonGrob(showp[, 1L], showp[, 2L], gp = gp))
  }
  switch(direction,
    lr = grid::rectGrob(x = 0, y = 0, width = reveal, height = 1,
                        just = c("left", "bottom"), gp = gp),
    rl = grid::rectGrob(x = 1, y = 0, width = reveal, height = 1,
                        just = c("right", "bottom"), gp = gp),
    bt = grid::rectGrob(x = 0, y = 0, width = 1, height = reveal,
                        just = c("left", "bottom"), gp = gp),
    tb = grid::rectGrob(x = 0, y = 1, width = 1, height = reveal,
                        just = c("left", "top"), gp = gp)
  )
}

# Map a linear frame fraction t in [0,1] through an easing curve, so a draw-on
# reveal can start slow, end slow, or both, instead of sweeping at constant
# speed. Pure; vectorised.
#' @noRd
ease_fraction <- function(t, easing = c("linear", "ease_in", "ease_out",
                                        "ease_in_out")) {
  easing <- match.arg(easing)
  t <- pmin(1, pmax(0, t))
  switch(easing,
    linear      = t,
    ease_in     = t * t,
    ease_out    = 1 - (1 - t)^2,
    ease_in_out = ifelse(t < 0.5, 2 * t * t, 1 - (-2 * t + 2)^2 / 2)
  )
}

# Clip a convex polygon (matrix cols x,y, not closed) to the half-plane
# a*x + b*y <= c (Sutherland-Hodgman against one edge). Used to build the
# diagonal wipe mask as the un-revealed half of the canvas.
#' @noRd
clip_halfplane <- function(poly, a, b, c) {
  inside <- function(p) a * p[1L] + b * p[2L] <= c + 1e-12
  isect  <- function(p, q) {
    dp <- a * p[1L] + b * p[2L] - c
    dq <- a * q[1L] + b * q[2L] - c
    tt <- dp / (dp - dq)
    c(p[1L] + tt * (q[1L] - p[1L]), p[2L] + tt * (q[2L] - p[2L]))
  }
  n <- nrow(poly)
  if (n == 0L) return(poly)
  out <- list()
  for (i in seq_len(n)) {
    cur <- poly[i, ]; prv <- poly[if (i == 1L) n else i - 1L, ]
    ci <- inside(cur); pri <- inside(prv)
    if (ci) {
      if (!pri) out[[length(out) + 1L]] <- isect(prv, cur)
      out[[length(out) + 1L]] <- cur
    } else if (pri) {
      out[[length(out) + 1L]] <- isect(prv, cur)
    }
  }
  if (!length(out)) return(matrix(numeric(0), ncol = 2L))
  do.call(rbind, out)
}

# Draw `grob` revealing only `reveal` (0..1) of it. On devices supporting alpha
# viewport masks (ragg, cairo png, pdf on R >= 4.1), masks the grob directly so
# transparent/translucent grounds, textured papers, and ggplot2's clip = "off"
# viewports all reveal cleanly across every wipe direction. Falls back to an
# opaque overpaint mask on legacy devices without mask support.
draw_reveal <- function(grob, reveal, direction, canvas) {
  reveal <- max(min(reveal, 1), 0)
  grid::grid.newpage()
  if (reveal >= 1) {
    grid::grid.draw(grob)
    return(invisible())
  }
  opaque_canvas <- is_opaque_colour(canvas)
  if (reveal <= 0) {
    if (opaque_canvas) {
      grid::grid.rect(gp = grid::gpar(fill = canvas, col = NA))
    }
    return(invisible())
  }

  if (device_supports_alpha_mask()) {
    if (opaque_canvas) {
      grid::grid.rect(gp = grid::gpar(fill = canvas, col = NA))
    }
    mask <- reveal_mask_grob(reveal, direction)
    if (!is.null(mask)) {
      grid::pushViewport(grid::viewport(mask = mask))
      on.exit(grid::popViewport(), add = TRUE)
      grid::grid.draw(grob)
    }
    return(invisible())
  }

  # Legacy fallback for devices without alpha-mask support.
  grid::grid.draw(grob)
  if (!opaque_canvas) return(invisible())
  hide    <- 1 - reveal
  mask_gp <- grid::gpar(fill = canvas, col = NA)

  if (direction == "radial") {
    # True circular iris in device inches: canvas rect with a circular hole
    # (even-odd fill), so non-square aspect ratios stay circular.
    w_in    <- as.numeric(grid::convertWidth(grid::unit(1, "npc"), "inches"))
    h_in    <- as.numeric(grid::convertHeight(grid::unit(1, "npc"), "inches"))
    rmax_in <- 0.5 * sqrt(w_in^2 + h_in^2) * 1.02
    rad_in  <- reveal * rmax_in
    th      <- seq(0, 2 * pi, length.out = 65L)
    sq_x    <- c(0, w_in, w_in, 0)
    sq_y    <- c(0, 0, h_in, h_in)
    ci_x    <- w_in / 2 + rad_in * cos(th)
    ci_y    <- h_in / 2 + rad_in * sin(th)
    mask <- grid::pathGrob(
      x = grid::unit(c(sq_x, ci_x), "inches"),
      y = grid::unit(c(sq_y, ci_y), "inches"),
      id = c(rep(1L, 4L), rep(2L, length(th))),
      rule = "evenodd", gp = mask_gp
    )
    grid::grid.draw(mask)
    return(invisible())
  }

  if (direction == "diag") {
    # Wipe along the top-left -> bottom-right diagonal. Reveal where the diagonal
    # progress (x + (1 - y)) / 2 <= reveal, i.e. x - y <= 2*reveal - 1. Mask the
    # complementary half-plane.
    k     <- 2 * reveal - 1
    sq    <- matrix(c(0, 0, 1, 0, 1, 1, 0, 1), ncol = 2L, byrow = TRUE)
    hidep <- clip_halfplane(sq, a = -1, b = 1, c = -k)   # keep -x + y <= -k
    if (nrow(hidep) >= 3L) {
      grid::grid.draw(grid::polygonGrob(hidep[, 1L], hidep[, 2L], gp = mask_gp))
    }
    return(invisible())
  }

  rect <- switch(direction,
    lr = grid::rectGrob(x = reveal, width = hide, just = "left",   gp = mask_gp),
    rl = grid::rectGrob(x = 0,      width = hide, just = "left",   gp = mask_gp),
    bt = grid::rectGrob(y = 1,      height = hide, just = "top",   gp = mask_gp),
    tb = grid::rectGrob(y = 0,      height = hide, just = "bottom", gp = mask_gp)
  )
  grid::grid.draw(rect)
  invisible()
}

# inches-per-unit so we can convert device size to pixels for the GIF encoder
dev_per_inch <- function(units) {
  switch(units, "in" = 1, "cm" = 2.54, "mm" = 25.4, "px" = NA_real_, 1)
}
