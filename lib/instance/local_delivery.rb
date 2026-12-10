require "fileutils"
require "securerandom"

module Instance
  # One private MIME file per message, readable by ordinary email clients.
  class LocalDelivery
    attr_accessor :settings

    def initialize(settings = {})
      @settings = settings
    end

    def deliver!(mail)
      directory = settings.fetch(:location)
      FileUtils.mkdir_p(directory, mode: 0o700)
      File.chmod(0o700, directory)
      name = "#{Time.now.utc.strftime("%Y%m%dT%H%M%S")}-#{SecureRandom.uuid}.eml"
      File.open(File.join(directory, name), File::WRONLY | File::CREAT | File::EXCL, 0o600) { |file| file.write(mail.encoded) }
    end
  end
end
