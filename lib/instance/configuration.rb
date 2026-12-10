require "uri"

module Instance
  class Configuration
    def initialize(production: Rails.env.production?, root: Rails.root)
      @production = production
      @root = root
    end

    def validate!
      url_options
      smtp_settings if delivery_method == :smtp
      self
    end

    def url_options
      uri = public_uri
      {host: uri.host, protocol: uri.scheme, port: uri.port}
    end

    def https?
      public_uri.scheme == "https"
    end

    def delivery_method
      method = AppConfig::MAIL_DELIVERY_METHOD.to_s.strip
      method = smtp_supplied? ? "smtp" : "local" if method.empty?
      raise ArgumentError, "MAIL_DELIVERY_METHOD must be local or smtp" unless %w[local smtp].include?(method)

      method.to_sym
    end

    def from
      sender = AppConfig::MAIL_FROM.to_s.strip
      sender.empty? ? "Stakkd <noreply@#{public_uri.host}>" : sender
    end

    def reply_to
      AppConfig::MAIL_REPLY_TO.to_s.strip
    end

    def storage_path
      File.join(@root.to_s, "storage", "mail")
    end

    def smtp_settings
      address = AppConfig::SMTP_ADDRESS.to_s.strip
      raise ArgumentError, "SMTP_ADDRESS is required for SMTP delivery" if address.empty?
      raise ArgumentError, "MAIL_FROM is required for SMTP delivery; use a sender allowed by your provider" if AppConfig::MAIL_FROM.to_s.strip.empty?

      encryption = smtp_encryption
      settings = {
        address: address, port: smtp_port(encryption),
        enable_starttls: encryption == "starttls", enable_starttls_auto: false,
        ssl: encryption == "tls", openssl_verify_mode: "peer",
        open_timeout: 10, read_timeout: 10
      }
      settings[:domain] = AppConfig::SMTP_DOMAIN unless AppConfig::SMTP_DOMAIN.to_s.strip.empty?
      settings.merge(smtp_credentials)
    end

    private

    def public_uri
      app_url = AppConfig::APP_URL.to_s.strip
      app_url = "http://localhost:#{AppConfig::APP_PORT}" if app_url.empty? && !@production
      uri = URI.parse(app_url)
      unless uri.is_a?(URI::HTTP) && uri.host && !uri.userinfo && !uri.query && !uri.fragment && ["", "/"].include?(uri.path)
        raise ArgumentError, "APP_URL must be the http(s) URL used to access Stakkd, without a path (e.g. http://192.168.1.20:3000)"
      end
      uri
    rescue URI::InvalidURIError
      raise ArgumentError, "APP_URL must be a valid http(s) URL"
    end

    def smtp_supplied?
      %i[SMTP_ADDRESS SMTP_PORT SMTP_USERNAME SMTP_PASSWORD SMTP_AUTHENTICATION SMTP_ENCRYPTION SMTP_DOMAIN].any? do |key|
        !AppConfig.const_get(key).to_s.strip.empty?
      end
    end

    def smtp_encryption
      encryption = AppConfig::SMTP_ENCRYPTION || "starttls"
      raise ArgumentError, "SMTP_ENCRYPTION must be starttls, tls, or none" unless %w[starttls tls none].include?(encryption)

      encryption
    end

    def smtp_port(encryption)
      port = Integer(AppConfig::SMTP_PORT || ((encryption == "tls") ? "465" : "587"), 10)
      raise ArgumentError, "SMTP_PORT must be between 1 and 65535" unless (1..65535).cover?(port)

      port
    end

    def smtp_credentials
      username = AppConfig::SMTP_USERNAME.to_s
      password = AppConfig::SMTP_PASSWORD.to_s
      if username.empty? != password.empty?
        raise ArgumentError, "Supply both SMTP_USERNAME and SMTP_PASSWORD, or neither for an unauthenticated relay"
      end
      return {} if username.empty?

      authentication = AppConfig::SMTP_AUTHENTICATION || "plain"
      raise ArgumentError, "SMTP_AUTHENTICATION must be plain, login, or cram_md5" unless %w[plain login cram_md5].include?(authentication)

      {user_name: username, password: password, authentication: authentication.to_sym}
    end
  end
end
