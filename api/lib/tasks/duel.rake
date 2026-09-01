namespace :duel do
  desc "Catch up anything whose scheduled job never ran (see OverdueSweepJob)"
  task sweep: :environment do
    swept = OverdueSweepJob.perform_now
    puts swept.to_json
  end
end
