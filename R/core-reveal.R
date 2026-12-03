# Layer 1 - stroke-by-stroke reveal along arc length (v2.2)
# Pure geometry helpers for progressive stroke drawing.
# No grid:: or ggplot2:: symbols (T-ARCH-01).

# ---- helpers ----------------------------------------------------------------

#' Validate reveal fraction `t`
#' @noRd
validate_reveal_t <- function(t, call = rlang::caller_env()) {
  if (!is.numeric(t) || length(t) != 1L || is.na(t)) {
    cli::cli_abort(
      "{.arg t} must be a single non-missing number.",
      call = call
    )
  }
  as.double(t)
}

#' Ensure a stroke (matrix or 2-column numeric data.frame) is a 2-column
#' numeric matrix carrying clean c("x", "y") column names
#' @noRd
ensure_xy_colnames <- function(m) {
  if (is.data.frame(m) && ncol(m) >= 2L &&
      is.numeric(m[[1L]]) && is.numeric(m[[2L]])) {
    return(cbind(x = as.double(m[[1L]]), y = as.double(m[[2L]])))
  }
  if (is.matrix(m) && ncol(m) >= 2L) {
    if (ncol(m) > 2L) m <- m[, 1:2, drop = FALSE]
    dimnames(m) <- list(NULL, c("x", "y"))
  }
  m
}

#' Truncate a single polyline (x, y) to remaining arc length `rem`
#' @noRd
truncate_polyline_xy <- function(x, y, sl, rem, eps) {
  n_seg <- length(sl)
  if (n_seg == 0L) return(list(x = as.double(x), y = as.double(y)))
  acc <- 0
  for (j in seq_len(n_seg)) {
    slen <- sl[j]
    if (acc + slen < rem - eps) {
      acc <- acc + slen
      next
    }
    if (rem - acc <= eps && j > 1L) {
      k <- seq_len(j)
      return(list(x = as.double(x[k]), y = as.double(y[k])))
    }
    if (slen <= eps || acc + slen - rem <= eps) {
      k <- seq_len(j + 1L)
      return(list(x = as.double(x[k]), y = as.double(y[k])))
    }
    frac  <- (rem - acc) / slen
    x_tip <- x[j] + frac * (x[j + 1L] - x[j])
    y_tip <- y[j] + frac * (y[j + 1L] - y[j])
    k     <- seq_len(j)
    return(list(
      x = as.double(c(x[k], x_tip)),
      y = as.double(c(y[k], y_tip))
    ))
  }
  list(x = as.double(x), y = as.double(y))
}

# ---- reveal_strokes ---------------------------------------------------------

#' Progressively reveal a list of sketch strokes by arc length
#'
#' Truncates a list of 2-column stroke matrices (such as those returned by
#' [roughen_polyline()], [hachure_fill()], or [sketch_fill()]) to the first
#' fraction `t` of their combined arc length. Completed strokes are kept intact
#' and the frontier stroke is linearly interpolated along its active segment so
#' the pen tip advances smoothly with `t`.
#'
#' @param strokes A list of 2-column numeric matrices (or 2-column numeric data
#'   frames) with `x` and `y` coordinates.
#' @param t Reveal fraction in `[0, 1]`. Values `<= 0` return an empty list;
#'   values `>= 1` return all strokes normalized to `c("x", "y")` matrices.
#' @return A list of 2-column numeric matrices with column names `c("x", "y")`.
#' @family sketch-core
#' @export
#' @examples
#' strokes <- roughen_polyline(c(0, 1, 2), c(0, 1, 0), seed = 1L)
#' reveal_strokes(strokes, 0.5)
reveal_strokes <- function(strokes, t) {
  t <- validate_reveal_t(t)
  n <- length(strokes)
  if (n == 0L || t <= 0) return(list())
  strokes <- lapply(strokes, ensure_xy_colnames)
  if (t >= 1) return(strokes)

  seg_lens    <- vector("list", n)
  stroke_lens <- numeric(n)
  for (i in seq_len(n)) {
    m <- strokes[[i]]
    if (is.matrix(m) && nrow(m) >= 2L && ncol(m) >= 2L) {
      dx <- diff(m[, 1L])
      dy <- diff(m[, 2L])
      sl <- sqrt(dx * dx + dy * dy)
      sl[!is.finite(sl)] <- 0
      seg_lens[[i]]  <- sl
      stroke_lens[i] <- sum(sl)
    } else {
      seg_lens[[i]]  <- numeric(0)
      stroke_lens[i] <- 0
    }
  }

  total_len <- sum(stroke_lens)
  if (total_len <= 0) {
    k <- min(n, as.integer(ceiling(t * n)))
    if (k <= 0L) return(list())
    return(lapply(strokes[seq_len(k)], ensure_xy_colnames))
  }

  target <- t * total_len
  eps    <- min(total_len * 1e-12, target * 0.5, (total_len - target) * 0.5)
  out    <- vector("list", n)
  k      <- 0L
  cum    <- 0

  for (i in seq_len(n)) {
    slen <- stroke_lens[i]
    if (cum + slen <= target + eps) {
      k        <- k + 1L
      out[[k]] <- ensure_xy_colnames(strokes[[i]])
      cum      <- cum + slen
      if (cum >= target - eps) break
    } else {
      rem <- target - cum
      m   <- strokes[[i]]
      tr  <- truncate_polyline_xy(m[, 1L], m[, 2L], seg_lens[[i]], rem, eps)
      k   <- k + 1L
      out[[k]] <- cbind(x = tr$x, y = tr$y)
      break
    }
  }

  out[seq_len(k)]
}

# ---- reveal_flat_strokes ----------------------------------------------------

#' Progressively reveal flat batched stroke vectors `(x, y, id)` by arc length
#'
#' Vector-batched counterpart to [reveal_strokes()] for grobs that pack multiple
#' strokes into flat `x`, `y`, `id` vectors (points, ellipses, icons). Returns
#' `kept_ids` alongside the truncated vectors so per-stroke `gp` values can be
#' subset cleanly.
#'
#' @param x,y Numeric coordinate vectors.
#' @param id Stroke identifier per vertex (length `length(x)`), or `NULL` for a
#'   single stroke.
#' @param t Reveal fraction in `[0, 1]`.
#' @return A list with components `x`, `y`, `id`, and `kept_ids`.
#' @noRd
reveal_flat_strokes <- function(x, y, id, t) {
  t <- validate_reveal_t(t)
  if (is.null(id)) id <- rep.int(1L, length(x))
  empty_id <- id[0L]
  if (length(x) == 0L || t <= 0) {
    return(list(x = numeric(0), y = numeric(0), id = empty_id,
                kept_ids = empty_id))
  }

  u_ids <- unique(id)
  if (t >= 1) {
    return(list(x = x, y = y, id = id, kept_ids = u_ids))
  }

  n      <- length(u_ids)
  groups <- split(seq_along(x), factor(id, levels = u_ids))

  seg_lens    <- vector("list", n)
  stroke_lens <- numeric(n)
  for (i in seq_len(n)) {
    idx <- groups[[i]]
    if (length(idx) >= 2L) {
      dx <- diff(x[idx])
      dy <- diff(y[idx])
      sl <- sqrt(dx * dx + dy * dy)
      sl[!is.finite(sl)] <- 0
      seg_lens[[i]]  <- sl
      stroke_lens[i] <- sum(sl)
    } else {
      seg_lens[[i]]  <- numeric(0)
      stroke_lens[i] <- 0
    }
  }

  total_len <- sum(stroke_lens)
  if (total_len <= 0) {
    k <- min(n, as.integer(ceiling(t * n)))
    if (k <= 0L) {
      return(list(x = numeric(0), y = numeric(0), id = empty_id,
                  kept_ids = empty_id))
    }
    keep_idx <- unlist(groups[seq_len(k)], use.names = FALSE)
    return(list(
      x        = x[keep_idx],
      y        = y[keep_idx],
      id       = id[keep_idx],
      kept_ids = u_ids[seq_len(k)]
    ))
  }

  target <- t * total_len
  eps    <- min(total_len * 1e-12, target * 0.5, (total_len - target) * 0.5)
  out_x  <- vector("list", n)
  out_y  <- vector("list", n)
  out_id <- vector("list", n)
  k      <- 0L
  cum    <- 0

  for (i in seq_len(n)) {
    idx  <- groups[[i]]
    slen <- stroke_lens[i]
    uid  <- u_ids[[i]]
    if (cum + slen <= target + eps) {
      k           <- k + 1L
      out_x[[k]]  <- x[idx]
      out_y[[k]]  <- y[idx]
      out_id[[k]] <- rep.int(uid, length(idx))
      cum         <- cum + slen
      if (cum >= target - eps) break
    } else {
      rem         <- target - cum
      tr          <- truncate_polyline_xy(x[idx], y[idx], seg_lens[[i]], rem, eps)
      k           <- k + 1L
      out_x[[k]]  <- tr$x
      out_y[[k]]  <- tr$y
      out_id[[k]] <- rep.int(uid, length(tr$x))
      break
    }
  }

  ks <- seq_len(k)
  list(
    x        = unlist(out_x[ks],  use.names = FALSE),
    y        = unlist(out_y[ks],  use.names = FALSE),
    id       = unlist(out_id[ks], use.names = FALSE),
    kept_ids = u_ids[ks]
  )
}

# ---- reveal_phases & current_reveal -----------------------------------------

#' Split an overall reveal fraction into outline and fill phases
#'
#' Outlines draw across `0 -> 0.55` while fills shade or hatch in across
#' `0.35 -> 1.0`, so filled shapes sketch their border first and colour in
#' second.
#'
#' @param t Reveal fraction in `[0, 1]`.
#' @return A list with numeric scalars `outline` and `fill` in `[0, 1]`.
#' @noRd
reveal_phases <- function(t) {
  t <- validate_reveal_t(t)
  list(
    outline = min(1, max(0, t / 0.55)),
    fill    = min(1, max(0, (t - 0.35) / 0.65))
  )
}

#' Active stroke reveal fraction from `options("ggsketch.reveal")`
#'
#' Returns `NULL` when unset, invalid, or `>= 1` so ordinary static rendering
#' incurs zero reveal overhead.
#'
#' @return `NULL`, or a numeric scalar in `[0, 1)`.
#' @noRd
current_reveal <- function() {
  opt <- getOption("ggsketch.reveal", NULL)
  if (is.null(opt) || !is.numeric(opt) || length(opt) != 1L ||
      is.na(opt) || opt >= 1) {
    return(NULL)
  }
  max(0, min(1, as.double(opt)))
}
