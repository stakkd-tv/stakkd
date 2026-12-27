require "rails_helper"

module Admin
  RSpec.describe BreadcrumbsHelper, type: :helper do
    describe "#admin_breadcrumbs" do
      it "prepends Administration and links parent pages in order" do
        helper.admin_breadcrumbs([
          {label: "Users", path: "/admin/users"},
          {label: "crxssed"}
        ])

        breadcrumbs = Capybara.string(helper.content_for(:breadcrumbs))
        list = breadcrumbs.find("nav[aria-label='Breadcrumb'] ol")
        expect(list).to have_css("li:first-child a[href='#{admin_root_path}']", text: "Administration")
        expect(list).to have_css("li:nth-child(2) a[href='/admin/users']", text: "Users")
        expect(list).to have_css("li:last-child[aria-current='page']", text: "crxssed")
        expect(list).to have_no_css("li:last-child a")
      end
    end
  end
end
