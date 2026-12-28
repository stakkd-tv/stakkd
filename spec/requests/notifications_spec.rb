require "rails_helper"

RSpec.describe "Notifications", type: :request do
  let(:recipient) { FactoryBot.create(:user, :confirmed) }
  let(:actor) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user: actor, body: "A reply") }

  def sign_in(user)
    allow(Current).to receive(:session).and_return(Session.new(user:))
    allow(Current).to receive(:user).and_return(user)
  end

  def create_notification(**attributes)
    Notification.create!(recipient:, actor:, source: comment, kind: "reply", **attributes)
  end

  describe "GET /notifications" do
    it "requires authentication" do
      get notifications_path

      expect(response).to redirect_to(new_session_path)
    end

    it "shows only the current user's notifications newest first and retains their original indicators" do
      sign_in(recipient)
      older = create_notification(created_at: 1.day.ago, read_at: 1.hour.ago)
      newer = create_notification
      someone_elses = create_notification(recipient: actor)

      get notifications_path

      expect(response).to have_http_status(:ok)
      rows = Nokogiri::HTML(response.body).css("li[id^='notification_']")
      expect(rows.map { |row| row["id"] }).to eq(["notification_#{newer.id}", "notification_#{older.id}"])
      expect(rows.first.key?("data-unread")).to be true
      expect(rows.last.key?("data-unread")).to be false
      assert_select "[data-nav-target='user'] a[href=?] i.ph-fill.ph-bell", notifications_path, count: 1
      assert_select "#sidebar a[href=?] i.ph-fill.ph-bell", notifications_path, count: 1
      assert_select "nav[aria-label='Account'] a[href=?] i.ph-fill.ph-bell", notifications_path, count: 1
      assert_select "[data-notifications-unread]", count: 0
      assert_select "li#notification_#{someone_elses.id}", count: 0
      assert_select "li#notification_#{newer.id} a[href=?] img", user_path(actor)
      expect(newer.reload.read_at).to be_present
      expect(someone_elses.reload.read_at).to be_nil
    end

    it "leaves notifications unread when an unsupported format is requested" do
      sign_in(recipient)
      notification = create_notification

      get notifications_path(format: :json)
      expect(response).to have_http_status(:not_acceptable)
      expect(notification.reload.read_at).to be_nil

      get notifications_path, headers: {"Accept" => "application/json"}
      expect(response).to have_http_status(:not_acceptable)
      expect(notification.reload.read_at).to be_nil
    end

    it "keeps the notification visible after the source is deleted" do
      sign_in(recipient)
      entry = create_notification
      comment.remove!

      get notifications_path

      assert_select "li#notification_#{entry.id}" do
        assert_select "strong", text: actor.username
        assert_select "a[href$='#comments']", count: 0
      end
    end

    it "leaves unread notifications alone on browser and Turbo prefetches and on HEAD requests" do
      sign_in(recipient)
      notification = create_notification

      get notifications_path, headers: {"Sec-Purpose" => "prefetch"}
      get notifications_path, headers: {"X-Sec-Purpose" => "prefetch"}
      head notifications_path

      expect(notification.reload.read_at).to be_nil
    end

    it "marks only unread entries on the shown page and preserves the first read time" do
      sign_in(recipient)
      stub_const("NotificationsController::PER_PAGE", 2)
      older = create_notification(created_at: 2.days.ago)
      previously_read = create_notification(created_at: 1.day.ago, read_at: 1.hour.ago)
      original_read_at = previously_read.reload.read_at
      shown = create_notification

      get notifications_path

      assert_select "[data-notifications-unread]", minimum: 1
      first_read_at = shown.reload.read_at
      expect(first_read_at).to be_present
      expect(previously_read.reload.read_at).to eq(original_read_at)
      expect(older.reload.read_at).to be_nil

      get notifications_path

      assert_select "li#notification_#{shown.id}[data-unread]", count: 0
      expect(shown.reload.read_at).to eq(first_read_at)

      get notifications_path(page: 2)

      assert_select "li#notification_#{older.id}[data-unread]", count: 1
      assert_select "[data-notifications-unread]", count: 0
      expect(older.reload.read_at).to be_present
    end
  end
end
