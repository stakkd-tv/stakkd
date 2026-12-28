require "rails_helper"

RSpec.describe "notifications/index.html.erb", type: :view do
  let(:recipient) { FactoryBot.create(:user, :confirmed) }
  let(:actor) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user: actor, body: "A reply") }

  before do
    def view.current_user = @current_user
    assign(:current_user, recipient)
    assign(:discussion_comments, {})
    assign(:notifications, recipient.notifications.paginate(page: 1, per_page: 20))
  end

  it "renders the empty state and the selected account navigation item" do
    render

    assert_select "h1", text: "Notifications"
    assert_select "header i.ph-fill.ph-bell[aria-hidden='true']"
    assert_select "p", text: "No notifications to show."
    assert_select "nav[aria-label='Account']" do
      assert_select "a[aria-current='page'][href=?]", notifications_path, text: "Notifications"
      assert_select "a[href=?]", user_path("me"), text: "Profile"
      assert_select "a[href=?]", user_settings_path, text: "Settings"
    end
    assert_select "nav[aria-label='Notification pages']", count: 0
  end

  it "renders dates, linked avatars and discussions, and indicators for unread rows" do
    earlier = recipient.notifications.create!(actor:, source: comment, kind: "mention",
      created_at: 1.day.ago, read_at: 1.hour.ago)
    recent = recipient.notifications.create!(actor:, source: comment, kind: "reply")
    assign(:discussion_comments, Comment.where(id: comment.id).preload(:record).index_by(&:id))
    assign(:notifications, recipient.notifications.preload(:actor, :source)
      .order(created_at: :desc).paginate(page: 1, per_page: 20))

    render

    assert_select "h2", text: "Today"
    assert_select "h2", text: "Earlier"
    assert_select "#notification_#{recent.id}[data-unread]" do
      assert_select "a[href=?] img", user_path(actor)
      assert_select "a[href=?]", franchise_path(record, anchor: "comments")
      assert_select "time[datetime]"
      assert_select "[aria-label='Unread notification']"
    end
    assert_select "#notification_#{earlier.id}[data-unread]", count: 0
  end

  it "shows the matching icon on each notification's discussion link" do
    target = record.comments.create!(user: recipient, body: "My comment")
    reaction = target.reactions.create!(user: actor, kind: "like")
    reply = recipient.notifications.create!(actor:, source: comment, kind: "reply")
    mention = recipient.notifications.create!(actor:, source: comment, kind: "mention")
    reacted = recipient.notifications.create!(actor:, source: reaction, kind: "reaction")
    assign(:discussion_comments, [comment, target].index_by(&:id))

    render

    {reply => "chat", mention => "at", reacted => "heart"}.each do |notification, icon|
      assert_select "#notification_#{notification.id} a[href=?] i.ph-fill.ph-#{icon}[aria-hidden='true']",
        franchise_path(record, anchor: "comments")
    end
  end

  it "renders the pagination links when there are newer and older entries" do
    3.times { recipient.notifications.create!(actor:, source: comment, kind: "reply") }
    assign(:notifications, recipient.notifications.preload(:actor, :source)
      .order(id: :desc).paginate(page: 2, per_page: 1))

    render

    assert_select "nav[aria-label='Notification pages']" do
      assert_select "a[href=?]", notifications_path(page: 1), text: "Newer notifications"
      assert_select "a[href=?]", notifications_path(page: 3), text: "Show older notifications"
    end
  end
end
