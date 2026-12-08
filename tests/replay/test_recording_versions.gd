extends TestCase
## Recordings fought in a version of the game other than this one.

## What subtitle() puts between its parts: a middle dot with a space on
## each side. Written by its code so that the file stays plain ASCII.
var SEP := " %s " % [String.chr(0xB7)]


func _recording(version: String) -> DuelRecording:
	var recording := DuelRecording.new()
	recording.game_version = version
	recording.sides[DuelRecording.OPPONENT] = {"name": "Rizzle Dram"}
	recording.recorded_at = "2026-09-28T21:30:05"
	recording.seconds = 48.2
	return recording


func test_the_game_has_a_version_to_compare_with() -> void:
	assert_false(SelfCheck.version().is_empty())


func test_a_recording_of_this_version_is_not_from_another() -> void:
	var recording := _recording(SelfCheck.version())
	assert_false(recording.fought_in_another_version())
	assert_eq(recording.subtitle(), "28 September 2026 at 21:30" + SEP + "48 s")


func test_a_recording_that_does_not_say_is_taken_to_be_of_this_version() -> void:
	var recording := _recording("")
	assert_false(recording.fought_in_another_version())
	assert_eq(recording.subtitle(), "28 September 2026 at 21:30" + SEP + "48 s")


func test_a_recording_of_another_version_says_so() -> void:
	var recording := _recording("0.0.1-older")
	assert_true(recording.fought_in_another_version())
	assert_eq(recording.subtitle(), "28 September 2026 at 21:30" + SEP + "48 s" + SEP + "fought in 0.0.1-older, played by the rules of %s" % [SelfCheck.version()])


func test_the_version_is_kept_when_written_and_read() -> void:
	var recording := _recording("0.0.1-older")
	var read := DuelRecording.from_dict(recording.to_dict())
	assert_eq(read.game_version, "0.0.1-older")
	assert_true(read.fought_in_another_version())
