## The test framework itself: a script error inside a test is a failure.
extends TestCase


class Boom extends TestCase:
	func test_ok() -> void:
		assert_true(true)

	func test_script_error() -> void:
		var o: Object = Resource.new()
		o.call("this_method_does_not_exist")
		assert_true(true, "never reached: the error aborts the test")


func test_script_error_fails_the_test() -> void:
	if TestCase.script_errors == null:
		print("  [SKIP] no Logger API in this Godot")
		return
	var suite := Boom.new()
	suite.quiet = true
	await suite.run_all()
	assert_eq(suite.get_pass_count(), 1, "the healthy test still passes")
	assert_eq(suite.get_fail_count(), 1, "the aborted test is counted as failed")
