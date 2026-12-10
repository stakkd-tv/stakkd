class MailDeliveryJob < ActionMailer::MailDeliveryJob
  # Keep the Rails delivery behavior, adding bounded retries for temporary SMTP/network errors.
  retry_on Net::OpenTimeout, Net::ReadTimeout, Net::SMTPServerBusy,
    Errno::ECONNRESET, Errno::ECONNREFUSED, SocketError,
    wait: :polynomially_longer, attempts: 5
end
