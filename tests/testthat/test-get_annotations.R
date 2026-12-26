test_that("crop_hints works as a standalone feature in get_annotations", {
  captured_query <- NULL
  mock_response <- jsonlite::toJSON(
    list(
      responses = list(
        list(
          cropHintsAnnotation = list(
            cropHints = list(
              list(
                boundingPoly = list(
                  vertices = list(
                    list(x = 10, y = 0),
                    list(x = 100, y = 0),
                    list(x = 100, y = 125),
                    list(x = 10, y = 125)
                  )
                ),
                confidence = 0.8,
                importanceFraction = 1
              )
            )
          )
        )
      )
    ),
    auto_unbox = TRUE
  )

  testthat::local_mocked_bindings(
    get_requests = function(query, api_version = "stable") {
      captured_query <<- query
      list(as.character(mock_response))
    },
    .package = "imgrec"
  )

  res <- get_annotations(
    images = "https://example.com/image.jpg",
    features = "crop_hints",
    max_res = 1,
    mode = "url"
  )

  expect_s3_class(res, "gvision_annotations")
  parsed_query <- jsonlite::fromJSON(captured_query, simplifyVector = FALSE)
  req <- parsed_query$requests[[1]]
  expect_equal(req$features[[1]]$type, "CROP_HINTS")
  expect_equal(unlist(req$imageContext$cropHintsParams$aspectRatios), c(0.8, 1, 1.2))

  parsed <- parse_annotations(res)
  expect_true("crop_hints" %in% names(parsed))
  expect_equal(nrow(parsed$crop_hints), 1)
  expect_equal(parsed$crop_hints$confidence, 0.8)
  expect_equal(parsed$crop_hints$importance_frac, 1)
  expect_equal(parsed$crop_hints$img_id, "https://example.com/image.jpg")
})

test_that("crop_hints works alongside other features and in 'all'", {
  captured_queries <- list()

  testthat::local_mocked_bindings(
    get_requests = function(query, api_version = "stable") {
      captured_queries[[length(captured_queries) + 1]] <<- query
      list('{"responses":[{}]}')
    },
    .package = "imgrec"
  )

  get_annotations(
    images = "https://example.com/image.jpg",
    features = c("label", "crop_hints"),
    max_res = 5,
    mode = "url"
  )
  combo_req <- jsonlite::fromJSON(captured_queries[[1]], simplifyVector = FALSE)$requests[[1]]
  combo_types <- vapply(combo_req$features, function(x) x$type, character(1))
  expect_equal(combo_types, c("LABEL_DETECTION", "CROP_HINTS"))
  expect_equal(unlist(combo_req$imageContext$cropHintsParams$aspectRatios), c(0.8, 1, 1.2))

  get_annotations(
    images = "https://example.com/image.jpg",
    features = "all",
    max_res = 5,
    mode = "url"
  )
  all_req <- jsonlite::fromJSON(captured_queries[[2]], simplifyVector = FALSE)$requests[[1]]
  all_types <- vapply(all_req$features, function(x) x$type, character(1))
  expect_true("CROP_HINTS" %in% all_types)
  expect_equal(unlist(all_req$imageContext$cropHintsParams$aspectRatios), c(0.8, 1, 1.2))
})

test_that("invalid features still raise an error", {
  expect_error(
    get_annotations(
      images = "https://example.com/image.jpg",
      features = "not_a_feature",
      max_res = 1,
      mode = "url"
    ),
    'invalid "features" provided'
  )
})
