require Rails.root.join("lib/instance/configuration")
require Rails.root.join("lib/instance/local_delivery")

# Tests never send externally; image builds do not need deployment credentials.
unless Rails.env.test? || AppConfig::SECRET_KEY_BASE_DUMMY.present?
  instance_config = Instance::Configuration.new.validate!
  if Rails.env.production?
    https = instance_config.https?
    Rails.application.config.assume_ssl = https
    Rails.application.config.force_ssl = https
  end
  Rails.application.config.x.instance_configuration = instance_config
  Rails.application.config.action_mailer.default_url_options = instance_config.url_options
  Rails.application.routes.default_url_options.merge!(instance_config.url_options)

  ActiveSupport.on_load(:action_mailer) do
    self.default_url_options = instance_config.url_options
    self.raise_delivery_errors = true

    default from: instance_config.from
    default reply_to: instance_config.reply_to unless instance_config.reply_to.empty?

    if instance_config.delivery_method == :local
      add_delivery_method :local, Instance::LocalDelivery, location: instance_config.storage_path
      self.delivery_method = :local
      Rails.logger.warn("Local mail delivery enabled: emails are stored privately in #{instance_config.storage_path}; use bin/rails mail:list")
    else
      self.delivery_method = :smtp
      self.smtp_settings = instance_config.smtp_settings
    end
  end
end
