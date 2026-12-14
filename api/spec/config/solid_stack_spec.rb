require "rails_helper"

# Jobs, the socket and the counters live in Postgres (docs/decisions.md, "Jobs,
# the socket and the counters in Postgres"). The production half of these
# files is never loaded by the test suite otherwise, and a typo in one only
# shows when the server boots.
RSpec.describe "Solid Queue, Cable and Cache configuration" do
  def production(file)
    ActiveSupport::ConfigurationFile.parse(Rails.root.join("config", file)).fetch("production")
  end

  it "runs the sweep under every scheduled job every hour, and it parses" do
    tasks = production("recurring.yml")

    expect(tasks.dig("overdue_sweep", "class")).to eq "OverdueSweepJob"
    tasks.each do |key, options|
      task = SolidQueue::RecurringTask.from_configuration(key, **options.symbolize_keys)
      expect(task).to be_valid, "#{key}: #{task.errors.full_messages.to_sentence}"
    end
    sweep = SolidQueue::RecurringTask.from_configuration("overdue_sweep", **tasks["overdue_sweep"].symbolize_keys)
    now = Time.current
    expect(sweep.next_time - now).to be <= 1.hour
  end

  it "broadcasts the chat through Solid Cable, in the main database" do
    cable = production("cable.yml")

    expect(cable["adapter"]).to eq "solid_cable"
    expect(cable).not_to have_key("connects_to")
  end

  it "has no Redis left anywhere in production" do
    production_rb = Rails.root.join("config/environments/production.rb").read

    expect(production_rb).to include("queue_adapter = :solid_queue", "cache_store = :solid_cache_store")
    expect(production_rb).not_to match(/redis|sidekiq/i)
  end
end
