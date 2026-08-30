# Turns three questions about how somebody plays into a starting band.
#
# We deliberately do not ask for a number, and we do not ask how many years
# they have played — a decade of weekend games says little about strength. The
# first question carries most of the weight because "do you beat a typical club
# player" is the single most predictive thing an amateur can tell us about
# themselves. See docs/decisions.md.
class SelfAssessment
  # Against a typical player at your club, you usually…
  VERSUS_CLUB_PLAYER = { "usually_win" => 4, "even" => 2, "usually_lose" => 0 }.freeze
  # Do you play tournaments?
  TOURNAMENTS        = { "regularly" => 2, "tried" => 1, "never" => 0 }.freeze
  # Does your serve land reliably?
  SERVE              = { "reliable" => 1, "half" => 0, "not_yet" => -1 }.freeze

  QUESTIONS = {
    "versus_club_player" => VERSUS_CLUB_PLAYER,
    "tournaments"        => TOURNAMENTS,
    "serve"              => SERVE
  }.freeze

  # Score runs -1..7.
  BANDS = [
    [ 1, "beginner" ],
    [ 4, "intermediate" ],
    [ 6, "advanced" ],
    [ 7, "pro" ]
  ].freeze

  class InvalidAnswer < StandardError; end

  def initialize(answers)
    @answers = (answers || {}).to_h.stringify_keys
  end

  def level
    BANDS.find { |ceiling, _| score <= ceiling }.last
  end

  def score
    QUESTIONS.sum do |question, options|
      answer = @answers[question]
      raise InvalidAnswer, "missing answer: #{question}" if answer.blank?
      options.fetch(answer.to_s) { raise InvalidAnswer, "bad answer for #{question}: #{answer}" }
    end
  end
end
