# frozen_string_literal: true

# Email of a notification (NUTRI-059), sent by Notify and by the coach's daily
# digest. One layout, texts per kind in `notifications.kinds.*` (es).
class NoticeMailer < ApplicationMailer
  # The delivery job is enqueued once the caller's transaction commits: a
  # rolled-back check-in sends no email.
  class DeliveryJob < ActionMailer::MailDeliveryJob
    self.enqueue_after_transaction_commit = :always
  end

  self.delivery_job = DeliveryJob

  # params: user, kind, payload
  def notice
    @user = params[:user]
    text = NoticeText.new(params[:kind], params[:payload])
    @title = text.title
    @body = text.body
    @panel_url = backoffice_panel_notices_url if NotificationCatalog.coach_kinds.include?(params[:kind].to_s)
    @preferences_url = backoffice_panel_notification_preferences_url if @panel_url
    mail(to: @user.email, subject: @title)
  end

  # params: user, notices (the unread coach notices of the last 24 hours)
  def daily_digest
    @user = params[:user]
    @notices = params[:notices].map { |notice| { title: NoticeText.new(notice.kind, notice.payload).title,
                                                 body: NoticeText.new(notice.kind, notice.payload).body } }
    @panel_url = backoffice_panel_notices_url
    @preferences_url = backoffice_panel_notification_preferences_url
    mail(to: @user.email, subject: I18n.t("notifications.digest.subject", count: @notices.size))
  end
end
