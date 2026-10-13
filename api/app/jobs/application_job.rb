class ApplicationJob < ActiveJob::Base
  # Two matches confirming at once lock ratings in id order, so a deadlock
  # should not happen; if one does, the job runs again rather than the rating
  # silently never moving. Every job here re-checks its state under a lock.
  retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 3

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError
end
