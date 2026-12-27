module Admin
  module BreadcrumbsHelper
    def admin_breadcrumbs(items)
      root = {label: "Administration", path: admin_root_path}
      content_for :breadcrumbs, render("layouts/admin/breadcrumbs", items: [root, *items])
    end
  end
end
