#' Validate fill_style choice
#' @noRd
check_fill_style <- function(x, arg = rlang::caller_arg(x),
                              call = rlang::caller_env()) {
  choices <- c("hachure", "cross_hatch", "zigzag", "zigzag_line",
               "scribble", "dots", "dashed", "stipple", "pencil_shade",
               "solid", "watercolor")
  if (!is.character(x) || length(x) != 1L || !x %in% choices) {
    cli::cli_abort(
      "{.arg {arg}} must be one of {.or {choices}}, not {.val {x}}.",
      call = call
    )
  }
  invisible(x)
}
