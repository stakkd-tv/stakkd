class DeliveryChecksMailer < ApplicationMailer
  def check(recipient)
    mail to: recipient, subject: "Stakkd mail delivery check",
      body: "Stakkd mail delivery is configured.\nInstance: #{root_url}", content_type: "text/plain"
  end
end
