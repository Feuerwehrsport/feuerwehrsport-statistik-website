# frozen_string_literal: true

require 'resolv'

# Prüft das Format einer E-Mail-Adresse und mit `config.x.email_dns_check` zusätzlich per DNS, ob die Domain
# E-Mails annimmt
class EmailValidator < ActiveModel::EachValidator
  DNS_TIMEOUT = 5

  def validate_each(record, attribute, value)
    return if value.blank?
    return record.errors.add(attribute, :invalid) unless self.class.valid_format?(value)
    return if !self.class.dns_check? || self.class.mail_domain?(value.split('@').last)

    record.errors.add(attribute, :email_domain_without_mail)
  end

  def self.dns_check?
    Rails.configuration.x.email_dns_check == true
  end

  # Format aus der Standardbibliothek, dazu muss die Domain einen Punkt haben (kein `foo@localhost`)
  def self.valid_format?(email)
    email.match?(URI::MailTo::EMAIL_REGEXP) && email.split('@').last.include?('.')
  end

  # MX-Eintrag, ohne MX reicht ein A- oder AAAA-Eintrag. Ein Null-MX (RFC 7505) heißt: nimmt keine E-Mails an.
  # Bei einem DNS-Fehler oder Timeout liefert Resolv keine Einträge, die Adresse gilt dann als ungültig.
  def self.mail_domain?(domain)
    Resolv::DNS.open do |dns|
      dns.timeouts = DNS_TIMEOUT
      mx = dns.getresources(domain, Resolv::DNS::Resource::IN::MX)
      next mx.any? { |record| record.exchange.to_s.present? } if mx.any?

      [Resolv::DNS::Resource::IN::A, Resolv::DNS::Resource::IN::AAAA].any? do |type|
        dns.getresources(domain, type).any?
      end
    end
  end
end
