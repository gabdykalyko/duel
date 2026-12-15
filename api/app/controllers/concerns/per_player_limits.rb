# Limits on what one signed-in player can do in a window — sending messages,
# challenges, postings, links — on the same store as Rack::Attack (Solid
# Cache in production, so every process counts together). Rack::Attack limits a source;
# these limit a person, which is what stops one account messaging the whole
# city. The numbers are far above what somebody arranging games produces.
#
#   limit_per_player :create, to: 20, within: 1.hour
#
# The API counts `current_user` and answers JSON; the site (SiteController)
# counts `current_player` and answers with a page, by overriding
# `limited_player_id` and `too_many_requests`.
module PerPlayerLimits
  extend ActiveSupport::Concern

  class_methods do
    def limit_per_player(*actions, to:, within:, name: nil)
      rate_limit to: to, within: within, only: actions,
                 by: -> { limited_player_id },
                 store: Rack::Attack.cache.store,
                 name: name || "#{controller_path}/#{actions.join(',')}/#{within.to_i}",
                 with: -> { too_many_requests }
    end
  end

  private

  def limited_player_id = current_user.id

  def too_many_requests
    render json: { error: I18n.t("errors.slow_down") }, status: :too_many_requests
  end
end
