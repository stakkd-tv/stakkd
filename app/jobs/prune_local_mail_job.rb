class PruneLocalMailJob < ApplicationJob
  def perform
    config = Rails.application.config.x.instance_configuration
    return unless config&.delivery_method == :local

    Dir.glob(File.join(config.storage_path, "*.eml")).each do |path|
      File.delete(path) if File.mtime(path) < 7.days.ago
    end
  end
end
