module AppConfig
  # Required configs
  TYPESENSE_SEARCH_API_KEY = ENV.fetch("TYPESENSE_SEARCH_API_KEY")
  TYPESENSE_API_KEY = ENV.fetch("TYPESENSE_API_KEY")
  TYPESENSE_HOST = ENV.fetch("TYPESENSE_HOST")
  TYPESENSE_PORT = ENV.fetch("TYPESENSE_PORT")
  TYPESENSE_PROTOCOL = ENV.fetch("TYPESENSE_PROTOCOL")
  SECRET_KEY_BASE = ENV.fetch("SECRET_KEY_BASE")

  # Required in production; validated by Instance::Configuration outside image builds.
  APP_URL = ENV["APP_URL"]

  # Required when SMTP is selected; local delivery works without these.
  MAIL_FROM = ENV["MAIL_FROM"]
  SMTP_ADDRESS = ENV["SMTP_ADDRESS"]

  # Optional configs
  YOUTUBE_API_KEY = ENV["YOUTUBE_API_KEY"]

  # Public instance URL and outgoing email defaults.
  # Match Procfile.dev; Foreman gives each process a different PORT value.
  APP_PORT = ENV.fetch("RAILS_PORT", "3000")
  MAIL_DELIVERY_METHOD = ENV["MAIL_DELIVERY_METHOD"]
  MAIL_REPLY_TO = ENV.fetch("MAIL_REPLY_TO", "")
  SMTP_PORT = ENV["SMTP_PORT"]
  SMTP_USERNAME = ENV["SMTP_USERNAME"]
  SMTP_PASSWORD = ENV["SMTP_PASSWORD"]
  SMTP_AUTHENTICATION = ENV["SMTP_AUTHENTICATION"]
  SMTP_ENCRYPTION = ENV["SMTP_ENCRYPTION"]
  SMTP_DOMAIN = ENV["SMTP_DOMAIN"]

  # Optional Rails build flag; image asset builds need no mail configuration.
  SECRET_KEY_BASE_DUMMY = ENV["SECRET_KEY_BASE_DUMMY"]
end
