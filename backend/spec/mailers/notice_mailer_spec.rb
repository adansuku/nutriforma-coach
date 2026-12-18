# frozen_string_literal: true

require "rails_helper"

RSpec.describe NoticeMailer do
  let(:user) { create(:user, email: "ana@test.com") }

  def notice_mail(kind, payload = {})
    described_class.with(user: user, kind: kind, payload: payload).notice
  end

  it "has a subject, body and label in every locale for every kind" do
    I18n.available_locales.each do |locale|
      I18n.with_locale(locale) do
        NotificationCatalog::ALL_KINDS.each do |kind|
          text = NoticeText.new(kind, {})
          expect(text.title).to be_present
          expect(text.body).to be_present
          expect(I18n.t("notifications.kinds.#{kind}.label")).to be_present
        end
      end
    end
  end

  it "renders the coach's check-in email in Spanish with html and text parts" do
    mail = notice_mail("checkin_received", { "client_name" => "Marta Ruiz", "week" => 3 })

    expect(mail.to).to eq([ "ana@test.com" ])
    expect(mail.subject).to eq("Marta Ruiz ha enviado su check-in")
    expect(mail.html_part.body.to_s).to include("Marta Ruiz", "semana 3", "/admin/panel/notices")
    expect(mail.text_part.body.to_s).to include("Marta Ruiz", "semana 3", "/admin/panel/notification_preferences")
  end

  it "renders every notice kind without missing translations" do
    NotificationCatalog::NOTICE_KINDS.each do |kind|
      mail = notice_mail(kind, { "client_name" => "Marta", "coach_name" => "Luis", "session_name" => "Fuerza",
                                 "week" => 1, "days" => 5, "area" => "rodilla", "comment" => "Bien" })

      expect(mail.subject).to be_present
      expect(mail.html_part.body.to_s).to be_present
      expect(mail.text_part.body.to_s).to be_present
    end
  end

  it "puts the coach's comment in the athlete's email, without panel links" do
    mail = notice_mail("coach_comment", { "coach_name" => "Luis", "comment" => "Buen trabajo" })

    expect(mail.html_part.body.to_s).to include("Luis dice: Buen trabajo")
    expect(mail.html_part.body.to_s).not_to include("/admin/panel")
  end

  it "uses MAILER_FROM as sender when set" do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("MAILER_FROM", anything).and_return("Equipo <hola@test.com>")

    expect(notice_mail("plan_assigned").from).to eq([ "hola@test.com" ])
  end

  it "renders the daily digest with every notice" do
    notices = [ create(:notice, user: user, kind: "checkin_received", payload: { client_name: "Marta" }),
                create(:notice, user: user, kind: "client_inactive", payload: { client_name: "Pablo", days: 6 }) ]

    mail = described_class.with(user: user, notices: notices).daily_digest

    expect(mail.subject).to eq("Tienes 2 aviso(s) sin leer")
    expect(mail.html_part.body.to_s).to include("Marta", "Pablo", "6 días")
    expect(mail.text_part.body.to_s).to include("/admin/panel/notices")
  end
end
