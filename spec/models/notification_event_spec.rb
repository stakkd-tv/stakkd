require "rails_helper"

RSpec.describe NotificationEvent, type: :model do
  describe "associations" do
    it { should belong_to(:recipient).class_name("User").required }
    it { should belong_to(:subject).required }
  end

  describe "validations" do
    it { should validate_presence_of(:event_key) }
  end

  describe "database constraints" do
    it { should have_db_index([:recipient_id, :subject_type, :subject_id, :event_key]).unique }
  end
end
