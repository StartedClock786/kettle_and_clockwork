extends GdUnitTestSuite
## Slice 3 chunk 7: the dialogue box types at 40 characters per second
## (plan section 4.7). TypeWriter is pure; time is injected.


func test_types_forty_characters_per_second() -> void:
	var t := TypeWriter.new()
	t.start(100)
	assert_int(t.step(0.5)).is_equal(20)
	assert_int(t.step(0.5)).is_equal(40)
	assert_bool(t.is_done()).is_false()


func test_a_tick_at_sixty_hz_shows_two_thirds_of_a_character() -> void:
	var t := TypeWriter.new()
	t.start(10)
	t.step(1.0 / 60.0)
	assert_int(t.shown).is_equal(0)
	t.step(1.0 / 60.0)
	assert_int(t.shown).is_equal(1)


func test_stops_at_the_end_of_the_line() -> void:
	var t := TypeWriter.new()
	t.start(30)
	t.step(5.0)
	assert_int(t.shown).is_equal(30)
	assert_bool(t.is_done()).is_true()


func test_complete_shows_everything_at_once() -> void:
	var t := TypeWriter.new()
	t.start(30)
	t.step(0.1)
	t.complete()
	assert_int(t.shown).is_equal(30)
	assert_bool(t.is_done()).is_true()


func test_a_new_line_starts_from_nothing() -> void:
	var t := TypeWriter.new()
	t.start(5)
	t.complete()
	t.start(8)
	assert_int(t.shown).is_equal(0)
	assert_bool(t.is_done()).is_false()


func test_an_empty_line_is_done_at_once() -> void:
	var t := TypeWriter.new()
	t.start(0)
	assert_bool(t.is_done()).is_true()


func test_plain_text_drops_bbcode() -> void:
	assert_str(TypeWriter.plain_text("A [b]bold[/b] [color=red]claim[/color].")).is_equal("A bold claim.")
	assert_str(TypeWriter.plain_text("No tags.")).is_equal("No tags.")
