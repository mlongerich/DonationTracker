# frozen_string_literal: true

require "digest"

# Builds the @mailinator.com address given to a donor without an email.
#
# Priority: phone, then address, then name. The same details always give the
# same address, which is how a returning donor is recognized.
#
# Characters an email can't contain are dropped. When that loses letters
# (Thai or accented text), a short fingerprint of the original is added, so
# two different donors don't end up with the same address.
#
# @example
#   PlaceholderEmail.new(name: "John Doe").to_s # => "JohnDoe@mailinator.com"
#
# @see Donor#set_defaults for the donor form and API
# @see DonorService for the CSV import
class PlaceholderEmail
  DOMAIN = "mailinator.com"
  NOT_ALLOWED = %r{[^a-zA-Z0-9.!\#$%&'*+/=?^_`\{|\}~-]}

  def initialize(name: nil, phone: nil, address_line1: nil, city: nil)
    @name = name
    @phone = phone
    @address = [ address_line1, city ].compact_blank.join("-")
  end

  def to_s
    "#{local_part}@#{DOMAIN}"
  end

  private

  attr_reader :name, :phone, :address

  def local_part
    return "anonymous-#{phone.gsub(/\D/, '')}" if phone.present?
    return "anonymous-#{clean(address.downcase)}" if address.present?

    clean(name.presence || "Anonymous")
  end

  def clean(text)
    cleaned = text.gsub(NOT_ALLOWED, "")
    return cleaned if text.ascii_only? && cleaned.present?

    [ cleaned.presence, Digest::SHA256.hexdigest(text)[0, 8] ].compact.join("-")
  end
end
