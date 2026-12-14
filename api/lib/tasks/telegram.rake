namespace :telegram do
  desc "Point the bot's webhook at https://APP_HOST/telegram/webhook (bin/docker-entrypoint runs this on every boot)"
  task set_webhook: :environment do
    next puts("[telegram] TELEGRAM_BOT_TOKEN not set, skipping webhook") unless TelegramBot.configured?
    next puts("[telegram] APP_HOST not set, skipping webhook") if ENV["APP_HOST"].blank?

    # /telegram/webhook is not under /api: the web client's middleware passes
    # a POST to any path straight to Rails (lib/middleware/web_client.rb).
    url = "https://#{ENV.fetch('APP_HOST')}/telegram/webhook"
    TelegramBot.call("setWebhook", url: url, secret_token: TelegramBot.webhook_secret,
                                   allowed_updates: %w[message callback_query])
    puts "[telegram] webhook set: #{url}"
  rescue TelegramBot::Failed => e
    puts "[telegram] webhook NOT set: #{e.message}"
  end
end
