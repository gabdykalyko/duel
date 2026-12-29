# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc,
  # A phone number is private, and the sign-in secret (`secret`, above) is a
  # password for ten minutes: neither belongs in a log that a hosting
  # dashboard keeps. `code` is matched exactly, so a court code or a country
  # code still logs. `near` is
  # where the player is standing when they ask who is free nearby — used for
  # that one answer and never kept, so not logged either.
  :phone, /\Acode\z/, /\Anear\z/,
  # The bot's webhook carries a sign-in's token and code under other names:
  # "/start login_<token>" as the message's text, "ok:<token>:<code>" as the
  # pressed button's data, and the message's own buttons as callback_data.
  "message.text", "callback_query.data", "callback_data"
]
