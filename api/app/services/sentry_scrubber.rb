# What is left of an error report before it goes to Sentry, on top of
# `send_default_pii = false` (config/initializers/sentry.rb):
#
# - The query string, if Sentry kept any, is filtered like the logs
#   (filter_parameter_logging.rb): the chat socket's `token`, where a player
#   stands (`near`), a phone. sentry-ruby 7 already drops it with
#   send_default_pii off; this holds if that default ever changes.
# - A failed job's arguments are dropped. Duel's jobs take ids today, but
#   sentry-rails sends whatever they take, and the job class, the error and
#   the job id are enough to find the row.
module SentryScrubber
  FILTERED = "[filtered]".freeze

  def self.call(event)
    scrub_query(event)
    scrub_job_arguments(event)
    event
  end

  def self.scrub_query(event)
    request = event.respond_to?(:request) ? event.request : nil
    query = request&.query_string
    return if query.blank?

    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    request.query_string =
      if query.is_a?(Hash)
        filter.filter(query)
      else
        Rack::Utils.build_nested_query(filter.filter(Rack::Utils.parse_nested_query(query.to_s)))
      end
  end

  def self.scrub_job_arguments(event)
    extra = event.extra
    extra[:arguments] = FILTERED if extra.is_a?(Hash) && extra.key?(:arguments)
  end
end
