extends GdUnitTestSuite
## Proves the test harness itself runs.


func test_harness_runs() -> void:
	assert_bool(true).is_true()
