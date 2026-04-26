class RatingRecalculationJob < ApplicationJob
  queue_as :default

  def perform(match_id)
    match = Match.find(match_id)
    RatingRecalculator.call(match)
  end
end
