require "rails_helper"
require "tmpdir"

RSpec.describe PruneLocalMailJob, type: :job do
  describe "#perform" do
    it "removes only expired local messages" do
      Dir.mktmpdir do |directory|
        old = File.join(directory, "old.eml")
        fresh = File.join(directory, "fresh.eml")
        unrelated = File.join(directory, "keep.txt")
        [old, fresh, unrelated].each { |file| File.write(file, "message") }
        File.utime(8.days.ago.to_time, 8.days.ago.to_time, old, unrelated)
        config = instance_double(Instance::Configuration, delivery_method: :local, storage_path: directory)
        allow(Rails.application.config.x).to receive(:instance_configuration).and_return(config)

        described_class.perform_now

        expect(File.exist?(old)).to be(false)
        expect(File.exist?(fresh)).to be(true)
        expect(File.exist?(unrelated)).to be(true)
      end
    end

    it "leaves storage alone when SMTP is enabled" do
      config = instance_double(Instance::Configuration, delivery_method: :smtp)
      allow(Rails.application.config.x).to receive(:instance_configuration).and_return(config)
      expect(Dir).not_to receive(:glob)
      described_class.perform_now
    end
  end
end
