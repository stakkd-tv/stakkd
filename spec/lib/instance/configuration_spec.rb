require "rails_helper"

RSpec.describe Instance::Configuration do
  subject(:configuration) { described_class.new(production: production, root: "/rails") }

  let(:production) { true }

  before do
    %w[MAIL_DELIVERY_METHOD MAIL_FROM MAIL_REPLY_TO SMTP_ADDRESS SMTP_PORT SMTP_USERNAME SMTP_PASSWORD SMTP_AUTHENTICATION SMTP_ENCRYPTION SMTP_DOMAIN].each do |name|
      stub_const("AppConfig::#{name}", nil)
    end
    stub_const("AppConfig::APP_URL", "http://192.168.1.20:3000")
    stub_const("AppConfig::APP_PORT", "3000")
  end

  describe "#initialize" do
    it "defers validation until settings are requested" do
      stub_const("AppConfig::APP_URL", "invalid")
      expect { described_class.new }.not_to raise_error
    end
  end

  describe "#validate!" do
    it "accepts local delivery and returns the validated configuration" do
      expect(configuration.validate!).to equal(configuration)
    end

    it "rejects an invalid public URL at startup" do
      stub_const("AppConfig::APP_URL", "")
      expect { configuration.validate! }.to raise_error(ArgumentError, /APP_URL/)
    end

    it "rejects incomplete SMTP settings at startup" do
      stub_const("AppConfig::SMTP_USERNAME", "user")
      expect { configuration.validate! }.to raise_error(ArgumentError, /SMTP_ADDRESS/)
    end
  end

  describe "#url_options" do
    it "preserves a LAN hostname, protocol, and custom port" do
      expect(configuration.url_options).to eq(host: "192.168.1.20", protocol: "http", port: 3000)
    end

    it "requires an explicit production URL" do
      stub_const("AppConfig::APP_URL", "")
      expect { configuration.url_options }.to raise_error(ArgumentError, /APP_URL/)
    end

    it "rejects unsupported and sensitive URL components" do
      ["example.com", "ftp://example.com", "https://user:pass@example.com", "https://example.com/stakkd", "https://example.com?secret=x", "https://example.com/#fragment", "http://bad host"].each do |url|
        stub_const("AppConfig::APP_URL", url)
        expect { configuration.url_options }.to raise_error(ArgumentError, /APP_URL/)
      end
    end

    context "in development" do
      let(:production) { false }

      it "defaults to localhost and the configured app port" do
        stub_const("AppConfig::APP_URL", "")
        stub_const("AppConfig::APP_PORT", "4000")
        expect(configuration.url_options).to eq(host: "localhost", protocol: "http", port: 4000)
      end
    end
  end

  describe "#https?" do
    it "is false for an HTTP LAN instance" do
      expect(configuration.https?).to be(false)
    end

    it "is true for an HTTPS instance" do
      stub_const("AppConfig::APP_URL", "https://stakkd.example.com")
      expect(configuration.https?).to be(true)
    end
  end

  describe "#delivery_method" do
    it "defaults to local when no SMTP settings are supplied" do
      expect(configuration.delivery_method).to eq(:local)
    end

    it "selects SMTP when SMTP settings are supplied" do
      stub_const("AppConfig::SMTP_USERNAME", "user")
      expect(configuration.delivery_method).to eq(:smtp)
    end

    it "honors explicitly selected local delivery despite SMTP settings" do
      stub_const("AppConfig::MAIL_DELIVERY_METHOD", "local")
      stub_const("AppConfig::SMTP_ADDRESS", "unused")
      expect(configuration.delivery_method).to eq(:local)
    end

    it "rejects an unsupported delivery method" do
      stub_const("AppConfig::MAIL_DELIVERY_METHOD", "invalid")
      expect { configuration.delivery_method }.to raise_error(ArgumentError, /MAIL_DELIVERY_METHOD/)
    end

    context "in development" do
      let(:production) { false }

      it "uses local delivery by default" do
        expect(configuration.delivery_method).to eq(:local)
      end
    end
  end

  describe "#from" do
    it "defaults to a Stakkd address at the instance host" do
      expect(configuration.from).to eq("Stakkd <noreply@192.168.1.20>")
    end

    it "uses the configured sender" do
      stub_const("AppConfig::MAIL_FROM", " Stakkd <mail@example.com> ")
      expect(configuration.from).to eq("Stakkd <mail@example.com>")
    end
  end

  describe "#reply_to" do
    it "defaults to an empty reply-to" do
      expect(configuration.reply_to).to eq("")
    end

    it "uses the configured reply-to" do
      stub_const("AppConfig::MAIL_REPLY_TO", " support@example.com ")
      expect(configuration.reply_to).to eq("support@example.com")
    end
  end

  describe "#storage_path" do
    it "stores messages under the instance storage directory" do
      expect(configuration.storage_path).to eq("/rails/storage/mail")
    end
  end

  describe "#smtp_settings" do
    before do
      stub_const("AppConfig::SMTP_ADDRESS", "smtp.example.com")
      stub_const("AppConfig::MAIL_FROM", "mail@example.com")
    end

    it "requires STARTTLS and verifies certificates by default" do
      expect(configuration.smtp_settings).to include(enable_starttls: true, enable_starttls_auto: false, ssl: false, openssl_verify_mode: "peer", port: 587)
      expect(configuration.smtp_settings).not_to have_key(:authentication)
    end

    it "requires an SMTP address" do
      stub_const("AppConfig::SMTP_ADDRESS", "")
      expect { configuration.smtp_settings }.to raise_error(ArgumentError, /SMTP_ADDRESS/)
    end

    it "requires an explicitly configured sender" do
      stub_const("AppConfig::MAIL_FROM", "")
      expect { configuration.smtp_settings }.to raise_error(ArgumentError, /MAIL_FROM/)
    end

    it "supports implicit TLS and credentials" do
      stub_const("AppConfig::SMTP_ENCRYPTION", "tls")
      stub_const("AppConfig::SMTP_USERNAME", "user")
      stub_const("AppConfig::SMTP_PASSWORD", "secret")
      expect(configuration.smtp_settings).to include(ssl: true, enable_starttls: false, port: 465, user_name: "user", password: "secret", authentication: :plain)
    end

    it "supports an unencrypted private relay with a custom port and domain" do
      stub_const("AppConfig::SMTP_ENCRYPTION", "none")
      stub_const("AppConfig::SMTP_PORT", "2525")
      stub_const("AppConfig::SMTP_DOMAIN", "stakkd.home")
      expect(configuration.smtp_settings).to include(ssl: false, enable_starttls: false, port: 2525, domain: "stakkd.home")
    end

    it "supports an explicitly selected authentication method" do
      stub_const("AppConfig::SMTP_USERNAME", "user")
      stub_const("AppConfig::SMTP_PASSWORD", "secret")
      stub_const("AppConfig::SMTP_AUTHENTICATION", "login")
      expect(configuration.smtp_settings[:authentication]).to eq(:login)
    end

    it "rejects incomplete credentials" do
      stub_const("AppConfig::SMTP_USERNAME", "user")
      expect { configuration.smtp_settings }.to raise_error(ArgumentError, /both SMTP_USERNAME and SMTP_PASSWORD/)
    end

    it "rejects an unsupported authentication method" do
      stub_const("AppConfig::SMTP_USERNAME", "user")
      stub_const("AppConfig::SMTP_PASSWORD", "secret")
      stub_const("AppConfig::SMTP_AUTHENTICATION", "invalid")
      expect { configuration.smtp_settings }.to raise_error(ArgumentError, /SMTP_AUTHENTICATION/)
    end

    it "rejects unsupported encryption" do
      stub_const("AppConfig::SMTP_ENCRYPTION", "auto")
      expect { configuration.smtp_settings }.to raise_error(ArgumentError, /SMTP_ENCRYPTION/)
    end

    it "rejects ports outside the valid range" do
      stub_const("AppConfig::SMTP_PORT", "70000")
      expect { configuration.smtp_settings }.to raise_error(ArgumentError, /SMTP_PORT/)
    end
  end
end
