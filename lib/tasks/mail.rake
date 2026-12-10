namespace :mail do
  def local_mail_directory
    config = Rails.application.config.x.instance_configuration
    abort "Local mail storage is not enabled" unless config&.delivery_method == :local
    config.storage_path
  end

  desc "List locally stored messages (operator only)"
  task list: :environment do
    files = Dir.glob(File.join(local_mail_directory, "*.eml")).sort
    puts "No local messages." if files.empty?
    files.each do |path|
      message = Mail.read(path)
      puts "#{File.basename(path)} | #{message.to&.join(", ")} | #{message.subject}"
    end
  end

  desc "Read a local message and its links: mail:read[filename.eml] (operator only)"
  task :read, [:filename] => :environment do |_, args|
    filename = args[:filename].to_s
    abort "Supply a filename from mail:list" unless /\A[\w-]+\.eml\z/.match?(filename)
    path = File.join(local_mail_directory, filename)
    abort "Message not found" unless File.file?(path)
    message = Mail.read(path)
    puts "To: #{message.to&.join(", ")}\nSubject: #{message.subject}\n\n"
    part = message.text_part || message.html_part || message
    puts part.decoded
    links = message.all_parts.select { |item| !item.multipart? }.flat_map { |item| item.decoded.scan(%r{https?://[^\s<>"']+}) }.uniq
    puts "\nLinks:\n#{links.join("\n")}" unless links.empty?
  end

  desc "Delete locally stored emails older than 7 days, or mail:prune[days]"
  task :prune, [:days] => :environment do |_, args|
    days = Integer(args[:days] || "7", 10)
    abort "Days must be positive" unless days.positive?
    cutoff = Time.now - days * 86_400
    files = Dir.glob(File.join(local_mail_directory, "*.eml")).select { |path| File.mtime(path) < cutoff }
    files.each { |path| File.delete(path) }
    puts "Deleted #{files.length} local messages."
  end

  desc "Send a delivery check immediately: mail:check[recipient@example.com]"
  task :check, [:recipient] => :environment do |_, args|
    abort "Supply a recipient email address" if args[:recipient].to_s.strip.empty?
    DeliveryChecksMailer.check(args[:recipient]).deliver_now
    puts "Message accepted by the configured delivery method (this does not confirm inbox receipt)."
  end
end
