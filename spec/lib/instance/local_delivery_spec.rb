require "rails_helper"
require "tmpdir"

RSpec.describe Instance::LocalDelivery do
  describe "#initialize" do
    it "accepts delivery settings" do
      expect(described_class.new(location: "/rails/storage/mail").settings).to eq(location: "/rails/storage/mail")
    end
  end

  describe "#settings" do
    it "defaults to empty settings" do
      expect(described_class.new.settings).to eq({})
    end
  end

  describe "#settings=" do
    it "allows the mail library to replace delivery settings" do
      delivery = described_class.new
      delivery.settings = {location: "/rails/storage/mail"}
      expect(delivery.settings).to eq(location: "/rails/storage/mail")
    end
  end

  describe "#deliver!" do
    it "preserves separate readable messages with private permissions" do
      Dir.mktmpdir do |root|
        directory = File.join(root, "mail")
        delivery = described_class.new(location: directory)
        message = Mail.new do
          from "stakkd@example.com"
          to "person@example.com"
          subject "Confirm your account"
          body "http://localhost:3000/confirm?token=secret"
        end
        2.times { delivery.deliver!(message) }
        files = Dir.glob(File.join(directory, "*.eml"))
        expect(files.size).to eq(2)
        expect(File.stat(directory).mode & 0o777).to eq(0o700)
        files.each do |path|
          expect(File.stat(path).mode & 0o777).to eq(0o600)
          expect(Mail.read(path).body.decoded).to include("token=secret")
        end
      end
    end
  end
end
